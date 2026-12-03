import 'dart:async';

import 'controller_form_field.dart';
import 'field.dart' show SdkFieldSet;
import 'primitive.dart' show SdkObservationScope;

import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart' show RenderFlex;
import 'package:flutter/gestures.dart'
    show TapDragDownDetails, TapDragUpDetails;
import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

class SdkOtpInput extends StatefulWidget {
  const SdkOtpInput({
    super.key,
    required this.controller,
    required this.label,
    this.slotBuilder,
    this.groupStarts = const [],
    this.separatorBuilder,
    this.keyboardType,
    this.required = false,
    this.requiredMessage = 'Enter a code.',
    this.incompleteMessage,
    this.validator,
    this.onSaved,
    this.autofillHints = const [AutofillHints.oneTimeCode],
  });
  final OtpController controller;
  final String label, requiredMessage;
  final String? incompleteMessage;
  final bool required;
  final FormFieldValidator<String>? validator;
  final FormFieldSetter<String>? onSaved;
  final Widget Function(BuildContext, int, OtpSlot)? slotBuilder;
  final TextInputType? keyboardType;
  final List<String> autofillHints;

  /// Zero-based slot indexes that start another group. Duplicates and indexes
  /// outside the code are ignored.
  final List<int> groupStarts;

  /// Builds the separator before the given slot. Defaults to an en dash.
  final Widget Function(BuildContext, int)? separatorBuilder;

  @override
  State<SdkOtpInput> createState() => _OtpState();
}

class _OtpState extends State<SdkOtpInput>
    implements TextSelectionGestureDetectorBuilderDelegate {
  final field = GlobalKey<FormFieldState<String>>();
  bool inheritedDisabled = false, resetting = false;
  bool get disabled => c.disabled || inheritedDisabled;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    inheritedDisabled = SdkFieldSet.disabledOf(context);
  }

  @override
  final editableTextKey = GlobalKey<EditableTextState>();
  @override
  bool get forcePressEnabled => false;
  @override
  bool get selectionEnabled => !disabled;
  final slotsKey = GlobalKey();
  List<({int index, bool separator})> layout = const [];
  late final gestures = _SlotGestures(this);
  int? initialSlot;

  int? slotAt(Offset position) {
    final row = slotsKey.currentContext?.findRenderObject();
    if (row is! RenderFlex || disabled) return null;
    var index = 0;
    for (var box = row.firstChild; box != null; box = row.childAfter(box)) {
      if (box.size.contains(box.globalToLocal(position)))
        return layout[index].separator ? null : layout[index].index;
      index++;
    }
    return null;
  }

  void pressSlot(int index) {
    if (node.hasFocus) {
      c.pressSlot(index);
    } else {
      initialSlot = index;
      node.requestFocus();
    }
  }

  final observation = ValueObservationBinding<String>();
  OtpController get c => widget.controller;
  late final editor = TextEditingController(text: c.value);
  final node = FocusNode();
  final reasonKey = Object();
  bool writing = false;
  int request = 0;
  void update() {
    if (writing) return;
    writing = true;
    try {
      if (request != c.focusRequest) {
        request = c.focusRequest;
        node.requestFocus();
      }
      final formState = field.currentState;
      if (!resetting && formState != null && formState.value != c.value) {
        formState.didChange(c.value);
      }
      editor.value = TextEditingValue(
        text: c.editingValue,
        selection: TextSelection(
          baseOffset: c.editingSelection.start,
          extentOffset: c.editingSelection.end,
        ),
      );
    } finally {
      writing = false;
    }
    if (mounted) setState(() {});
  }

  void nativeEdit() {
    if (writing ||
        editor.value.composing.isValid && !editor.value.composing.isCollapsed)
      return;
    if (disabled) {
      update();
      return;
    }
    writing = true;
    try {
      final edit = editor.value;
      if (edit.text != c.editingValue) {
        final reason = Zone.current[reasonKey] as OtpReason? ?? OtpReason.input;
        if (reason == OtpReason.undo || reason == OtpReason.redo) {
          c.edit(edit.text, edit.selection.extentOffset, reason: reason);
        } else {
          final prefix = c.editingValue.substring(0, c.editingSelection.start);
          final suffix = c.editingValue.substring(c.editingSelection.end);
          if (edit.text.startsWith(prefix) &&
              edit.text.endsWith(suffix) &&
              edit.text.length > prefix.length + suffix.length) {
            final inserted = edit.text.substring(
              prefix.length,
              edit.text.length - suffix.length,
            );
            c.insert(inserted, reason: reason);
          } else {
            final normalized = c.normalizeInsertion(edit.text);
            if (normalized != null &&
                normalized != edit.text &&
                normalized.length == c.length) {
              c.edit(normalized, normalized.length, reason: reason);
            } else {
              c.edit(
                edit.text,
                edit.selection.extentOffset,
                reason: reason,
                deleting:
                    reason == OtpReason.input &&
                    edit.text.length < c.editingValue.length &&
                    edit.selection.isCollapsed,
              );
            }
          }
        }
      } else if (edit.selection.isValid) {
        c.select(edit.selection.start, edit.selection.end);
      }
    } finally {
      writing = false;
    }
    update();
  }

  void focusChanged() {
    c.didFocus(node.hasFocus);
    final slot = initialSlot;
    initialSlot = null;
    if (node.hasFocus && slot != null) c.pressSlot(slot);
  }

  @override
  void initState() {
    super.initState();
    request = c.focusRequest;
    c.addListener(update);
    node.addListener(focusChanged);
    editor.addListener(nativeEdit);
  }

  @override
  void didUpdateWidget(SdkOtpInput old) {
    super.didUpdateWidget(old);
    if (old.controller != c) {
      initialSlot = null;
      old.controller.removeListener(update);
      request = c.focusRequest;
      c.addListener(update);
      update();
    }
  }

  @override
  void dispose() {
    observation.dispose();
    c.removeListener(update);
    node.removeListener(focusChanged);
    editor.dispose();
    node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    observation.bind(
      SdkObservationScope.of(context, placement: observation),
      c,
      component: 'otp-input',
      key: 'value',
      action: 'setValue',
      extraActions: () => {'clear': (args) => args.isEmpty && c.clear()},
      label: widget.label,
      read: () => c.value,
      write: c.setValue,
      locked: () => true,
    );

    final slots = c.slots;
    layout = [
      for (final group in c.slotGroups(widget.groupStarts)) ...[
        if (group.start > 0) (index: group.start, separator: true),
        for (var i = group.start; i < group.end; i++)
          (index: i, separator: false),
      ],
    ];
    final input = Semantics(
      label: widget.label,
      enabled: !disabled,
      child: Stack(
        children: [
          ExcludeSemantics(
            child: Row(
              key: slotsKey,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (:index, :separator) in layout)
                  if (separator)
                    widget.separatorBuilder?.call(context, index) ??
                        const Text('–')
                  else
                    widget.slotBuilder?.call(context, index, slots[index]) ??
                        Container(
                          alignment: Alignment.center,
                          width: 32,
                          height: 40,
                          decoration: BoxDecoration(
                            border: Border(
                              bottom: BorderSide(
                                width: slots[index].active ? 2 : 1,
                              ),
                            ),
                          ),
                          child: Text(slots[index].character ?? ''),
                        ),
              ],
            ),
          ),
          Positioned.fill(
            child: Opacity(
              opacity: 0,
              alwaysIncludeSemantics: true,
              child: ExcludeFocus(
                excluding: disabled,
                child: IgnorePointer(
                  ignoring: disabled,
                  child: Focus(
                    canRequestFocus: false,
                    onKeyEvent: (_, event) {
                      if (event is KeyUpEvent) return KeyEventResult.ignored;
                      final kb = HardwareKeyboard.instance;
                      if (kb.isAltPressed ||
                          kb.isControlPressed ||
                          kb.isShiftPressed ||
                          kb.isMetaPressed)
                        return KeyEventResult.ignored;
                      final key = {
                        LogicalKeyboardKey.home: 'Home',
                        LogicalKeyboardKey.end: 'End',
                        LogicalKeyboardKey.arrowLeft: 'ArrowLeft',
                        LogicalKeyboardKey.arrowRight: 'ArrowRight',
                      }[event.logicalKey];
                      return key != null &&
                              c.key(
                                key,
                                rtl:
                                    Directionality.of(context) ==
                                    TextDirection.rtl,
                              )
                          ? KeyEventResult.handled
                          : KeyEventResult.ignored;
                    },
                    child: Actions(
                      actions: {
                        if (Actions.maybeFind<PasteTextIntent>(context) == null)
                          PasteTextIntent: _OtpAction<PasteTextIntent>(
                            reasonKey,
                            OtpReason.paste,
                          ),
                        if (Actions.maybeFind<UndoTextIntent>(context) == null)
                          UndoTextIntent: _OtpAction<UndoTextIntent>(
                            reasonKey,
                            OtpReason.undo,
                          ),
                        if (Actions.maybeFind<RedoTextIntent>(context) == null)
                          RedoTextIntent: _OtpAction<RedoTextIntent>(
                            reasonKey,
                            OtpReason.redo,
                          ),
                      },
                      child: gestures.buildGestureDetector(
                        behavior: HitTestBehavior.translucent,
                        child: EditableText(
                          key: editableTextKey,
                          rendererIgnoresPointer: true,
                          controller: editor,
                          focusNode: node,
                          readOnly: disabled || c.readOnly,
                          style: DefaultTextStyle.of(context).style,
                          cursorColor: const Color(0xff000000),
                          backgroundCursorColor: const Color(0xff777777),
                          autofillHints: widget.autofillHints,
                          autocorrect: false,
                          enableSuggestions: false,
                          keyboardType:
                              widget.keyboardType ??
                              (c.customPattern == null &&
                                      c.pattern == OtpPattern.digits
                                  ? TextInputType.number
                                  : TextInputType.text),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
    if (Form.maybeOf(context) == null &&
        !widget.required &&
        widget.validator == null &&
        widget.onSaved == null)
      return input;
    return ControllerFormField<String>(
      key: field,
      readValue: () => c.value,
      enabled: !disabled,
      validator: (_) {
        if (disabled || c.readOnly) return null;
        if (widget.required && c.value.isEmpty) return widget.requiredMessage;
        if (c.value.isNotEmpty && !c.complete) {
          return widget.incompleteMessage ??
              'Enter all ${c.length} characters.';
        }
        return widget.validator?.call(c.value);
      },
      onSaved: (_) {
        if (!disabled) widget.onSaved?.call(c.value);
      },
      resetController: () {
        resetting = true;
        try {
          c.reset();
        } finally {
          resetting = false;
        }
      },
      builder: (state) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          input,
          if (state.errorText case final error?)
            Semantics(liveRegion: true, child: Text(error)),
        ],
      ),
    );
  }
}

class _SlotGestures extends TextSelectionGestureDetectorBuilder {
  _SlotGestures(this.state) : super(delegate: state);
  final _OtpState state;
  int? lastSlot;

  // Nearby digits can fall inside the platform's multi-tap distance.
  bool pressedAnotherSlot(Offset position) {
    final slot = state.slotAt(position);
    if (slot == null || slot == lastSlot) return false;
    lastSlot = slot;
    state.pressSlot(slot);
    return true;
  }

  @override
  void onDoubleTapDown(TapDragDownDetails details) {
    if (!pressedAnotherSlot(details.globalPosition))
      super.onDoubleTapDown(details);
  }

  @override
  void onTripleTapDown(TapDragDownDetails details) {
    if (!pressedAnotherSlot(details.globalPosition))
      super.onTripleTapDown(details);
  }

  @override
  void onSingleTapUp(TapDragUpDetails details) {
    super.onSingleTapUp(details);
    lastSlot = state.slotAt(details.globalPosition);
    if (lastSlot case final slot?) state.pressSlot(slot);
  }
}

/// Keep the action's reason through the native editor's async clipboard read.
class _OtpAction<T extends Intent> extends Action<T> {
  _OtpAction(this.key, this.reason);
  final Object key;
  final OtpReason reason;
  @override
  Object? invoke(T intent) =>
      runZoned(() => callingAction?.invoke(intent), zoneValues: {key: reason});
}
