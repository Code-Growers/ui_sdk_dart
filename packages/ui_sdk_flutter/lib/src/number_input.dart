import 'controller_form_field.dart';
import 'primitive.dart';

import 'dart:async';

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'control.dart';
import 'direct_drag.dart';
import 'field.dart';
import 'number_editing.dart';

/// A number field with step buttons, keyboard steps and locale-aware
/// formatting.
class SdkNumberInput extends StatefulWidget {
  const SdkNumberInput({
    super.key,
    required this.controller,
    required this.label,
    this.restorationId,
    this.required = false,
    this.onSaved,
    this.validator,
    this.requiredMessage = "Enter a number.",
    this.incrementDisabled = false,
    this.decrementDisabled = false,
    this.incrementLabel = 'Increase',
    this.decrementLabel = 'Decrease',
    this.scrubLabel,
    this.verticalScrub = false,
    this.pixelsPerStep = 2,
  }) : assert(pixelsPerStep > 0);
  final NumberInputController controller;
  final String label, incrementLabel, decrementLabel;
  final bool required, incrementDisabled, decrementDisabled;
  final FormFieldSetter<double>? onSaved;
  final FormFieldValidator<double>? validator;
  final String requiredMessage;

  /// Restores the numeric value when the enclosing restoration scope resumes.
  final String? restorationId;
  final String? scrubLabel;
  final bool verticalScrub;
  final double pixelsPerStep;
  @override
  State<SdkNumberInput> createState() => _NumberState();
}

class _NumberState extends State<SdkNumberInput>
    with RestorationMixin, ControllerFormRestoration<SdkNumberInput> {
  final observation = ValueObservationBinding<double?>();

  NumberInputController get c => widget.controller;
  final node = FocusNode();
  final field = GlobalKey<FormFieldState<double>>();
  bool resetting = false;
  bool get disabled => c.isDisabled;

  late final editor = TextEditingController(text: c.text);
  int request = 0;
  Timer? wheel;
  RepeatPress? press;
  int? pressedDirection;
  Rect? buttonBounds;
  void Function(bool)? finishPress;

  TextInputType get keyboardType {
    final mode = c.inputMode(
      ios: defaultTargetPlatform == TargetPlatform.iOS,
      android: defaultTargetPlatform == TargetPlatform.android,
    );
    if (mode == NumberInputMode.text) return TextInputType.text;
    return TextInputType.numberWithOptions(
      signed: c.min < 0,
      decimal: c.fractionalInput,
    );
  }

  NumberStep get size => HardwareKeyboard.instance.isShiftPressed
      ? NumberStep.large
      : HardwareKeyboard.instance.isAltPressed
      ? NumberStep.small
      : NumberStep.normal;
  bool applyingEdit = false;

  // EditableText runs formatters when an IME accepts a candidate even if
  // its text stays the same and only the composing range disappears.
  late final formatter = TextInputFormatter.withFunction((old, next) {
    if (!next.composing.isCollapsed) return next;
    if (c.acceptsDraft(next.text)) {
      applyingEdit = true;
      try {
        c.type(next.text);
      } finally {
        applyingEdit = false;
      }
      if (c.text == next.text) return next;
    } else if (old.composing.isCollapsed) {
      return old;
    }
    return TextEditingValue(
      text: c.text,
      selection: TextSelection.collapsed(offset: c.text.length),
    );
  });

  @override
  String? get restorationId => widget.restorationId;
  @override
  String get serializedValue => c.formValue;
  @override
  void restoreValue(String saved) => c.restoreFormValue(saved);

  void sync() {
    saveFormState();
    if (!resetting && field.currentState?.value != c.value) {
      field.currentState?.didChange(c.value);
    }
    if (request != c.focusRequest) {
      request = c.focusRequest;
      node.requestFocus();
      editor.selection = TextSelection(
        baseOffset: 0,
        extentOffset: editor.text.length,
      );
    }
    if (!applyingEdit && editor.text != c.text) {
      editor.value = TextEditingValue(
        text: c.text,
        selection: TextSelection.collapsed(offset: c.text.length),
      );
    }
    if (mounted) setState(() {});
  }

  void focusChanged() {
    if (node.hasFocus) {
      removeNumberGroups(editor, c);
    } else {
      c.commitText();
    }
    c.setFocused(node.hasFocus);
  }

  @override
  void initState() {
    super.initState();
    request = c.focusRequest;
    c.addListener(sync);
    node.addListener(focusChanged);
  }

  void readLocale() => c.setInheritedLocale(
    Localizations.maybeLocaleOf(context)?.toLanguageTag(),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    c.setFormDisabled(this, SdkFieldSet.disabledOf(context));
    readLocale();
  }

  @override
  void didUpdateWidget(SdkNumberInput old) {
    super.didUpdateWidget(old);
    if (old.controller != c) {
      old.controller.removeListener(sync);
      old.controller.setFormDisabled(this, false);
      // Listeners can't rebuild while the tree changes.
      scheduleMicrotask(() {
        old.controller.setFocused(false);
        if (mounted) c.setFocused(node.hasFocus);
      });
      c.setFormDisabled(this, SdkFieldSet.disabledOf(context));
      wheel?.cancel();
      clearPress();
      request = c.focusRequest;
      readLocale();
      c.addListener(sync);
      sync();
    }
  }

  @override
  void dispose() {
    observation.dispose();
    wheel?.cancel();
    clearPress();
    c.removeListener(sync);
    c.setFormDisabled(this, false);
    final owner = c;
    scheduleMicrotask(() => owner.setFocused(false));
    node.removeListener(focusChanged);
    node.dispose();
    editor.dispose();
    super.dispose();
  }

  void clearPress() {
    press?.end(cancelled: true);
    press = null;
    finishPress = null;
    pressedDirection = null;
    buttonBounds = null;
  }

  bool slotDisabled(int direction) =>
      direction > 0 ? widget.incrementDisabled : widget.decrementDisabled;

  Widget button(int direction) {
    final owner = c;
    final enabled =
        !slotDisabled(direction) && !disabled && owner.canStep(direction);
    final reason = direction > 0
        ? NumberInputReason.incrementPress
        : NumberInputReason.decrementPress;
    bool step(bool large) =>
        owner.stepBy(
          direction,
          size: large ? NumberStep.large : NumberStep.normal,
          reason: reason,
        ) &&
        owner.canStep(direction);
    return ExcludeFocusTraversal(
      child: SdkActionControl(
        focusableWhenDisabled:
            owner.readOnly && !disabled && !slotDisabled(direction),
        label: direction > 0 ? widget.incrementLabel : widget.decrementLabel,
        button: true,
        pointerActivation: false,
        activate: enabled
            ? () {
                step(HardwareKeyboard.instance.isShiftPressed);
                owner.endPress(reason);
              }
            : null,
        child: Builder(
          builder: (context) => DirectDragSurface(
            claimRelease: true,
            start: (event) {
              if (press != null || !enabled || !owner.canStep(direction)) {
                return false;
              }
              final source = activationSource(event.kind),
                  large = HardwareKeyboard.instance.isShiftPressed;
              final box = context.findRenderObject() as RenderBox;
              buttonBounds = MatrixUtils.transformRect(
                box.getTransformTo(null),
                Offset.zero & box.size,
              );
              pressedDirection = direction;
              final held = press = RepeatPress(
                deferTap:
                    source == ChangeSource.touch || source == ChangeSource.pen,
                disabled: () =>
                    !mounted ||
                    disabled ||
                    slotDisabled(direction) ||
                    !owner.canStep(direction),
                step: () => withActivationSource(source, () => step(large)),
              );
              finishPress = (cancelled) {
                press = null;
                finishPress = null;
                pressedDirection = null;
                buttonBounds = null;
                withActivationSource(source, () {
                  held.end(
                    cancelled: cancelled,
                    tap: () => step(HardwareKeyboard.instance.isShiftPressed),
                  );
                  owner.endPress(reason);
                });
              };
              if (source == ChangeSource.mouse) node.requestFocus();
              held.start();
              return true;
            },
            move: (event) {
              if (pressedDirection != direction) return false;
              press?.inside = buttonBounds?.contains(event.position) ?? false;
              return event.kind == PointerDeviceKind.mouse;
            },
            end: (cancelled) {
              if (pressedDirection == direction) finishPress?.call(cancelled);
            },
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Text(direction > 0 ? '+' : '−'),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.controller;
    observation.bind(
      SdkObservationScope.of(context, placement: observation),
      m,
      component: 'number-input',
      extraActions: m.observationActions,
      key: 'value',
      action: 'setValue',
      read: () => m.value,
      write: m.setValue,
      locked: () => m.locked || disabled,
      label: widget.label,
    );
    return ControllerFormField<double>(
      key: field,
      readValue: () => c.value,
      enabled: !disabled,
      onSaved: (_) => widget.onSaved?.call(c.value),
      validator: (_) => disabled
          ? null
          : widget.required && c.value == null
          ? widget.requiredMessage
          : widget.validator?.call(c.value),
      resetController: () {
        resetting = true;
        try {
          c.reset();
        } finally {
          resetting = false;
        }
      },
      builder: (field) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              if (widget.scrubLabel != null)
                SdkNumberScrubArea(
                  controller: c,
                  vertical: widget.verticalScrub,
                  pixelsPerStep: widget.pixelsPerStep,
                  child: Text(widget.scrubLabel!),
                ),
              button(-1),
              Expanded(
                child: Semantics(
                  label: widget.label,
                  enabled: !disabled,
                  child: Listener(
                    onPointerSignal: (e) {
                      if (e is! PointerScrollEvent ||
                          !c.wheel ||
                          !node.hasFocus ||
                          c.locked ||
                          HardwareKeyboard.instance.isControlPressed ||
                          e.scrollDelta.dy == 0 ||
                          e.scrollDelta.dx.abs() > e.scrollDelta.dy.abs()) {
                        return;
                      }
                      GestureBinding.instance.pointerSignalResolver.register(
                        e,
                        (_) {
                          c.stepBy(
                            e.scrollDelta.dy < 0 ? 1 : -1,
                            size: size,
                            reason: NumberInputReason.wheel,
                          );
                          wheel?.cancel();
                          wheel = Timer(
                            const Duration(milliseconds: 300),
                            () =>
                                c.endInteraction(only: NumberInputReason.wheel),
                          );
                        },
                      );
                    },
                    child: Focus(
                      canRequestFocus: false,
                      onKeyEvent: (_, event) {
                        final name = {
                          LogicalKeyboardKey.arrowUp: 'ArrowUp',
                          LogicalKeyboardKey.arrowDown: 'ArrowDown',
                          LogicalKeyboardKey.home: 'Home',
                          LogicalKeyboardKey.end: 'End',
                          LogicalKeyboardKey.pageUp: 'PageUp',
                          LogicalKeyboardKey.pageDown: 'PageDown',
                        }[event.logicalKey];
                        if (name == null ||
                            !editor.value.composing.isCollapsed) {
                          return KeyEventResult.ignored;
                        }
                        if (event is KeyUpEvent) {
                          c.endInteraction(only: NumberInputReason.stepKey);
                          return KeyEventResult.ignored;
                        }
                        final kb = HardwareKeyboard.instance;
                        return !kb.isMetaPressed &&
                                !kb.isControlPressed &&
                                c.key(
                                  name,
                                  shift: kb.isShiftPressed,
                                  alt: kb.isAltPressed,
                                )
                            ? KeyEventResult.handled
                            : KeyEventResult.ignored;
                      },
                      child: ExcludeFocus(
                        excluding: disabled,
                        child: IgnorePointer(
                          ignoring: disabled,
                          child: EditableText(
                            controller: editor,
                            focusNode: node,
                            readOnly: c.readOnly || disabled,
                            autocorrect: false,
                            enableSuggestions: false,
                            inputFormatters: [formatter],
                            keyboardType: keyboardType,
                            style: DefaultTextStyle.of(context).style,
                            cursorColor: const Color(0xff222222),
                            backgroundCursorColor: const Color(0xff777777),
                            onSubmitted: (_) => c.commitText(),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              button(1),
            ],
          ),
          if (field.errorText case final error?)
            Semantics(liveRegion: true, child: Text(error)),
        ],
      ),
    );
  }
}

/// Changes a number by dragging across this area.
class SdkNumberScrubArea extends StatefulWidget {
  const SdkNumberScrubArea({
    super.key,
    required this.controller,
    required this.child,
    this.vertical = false,
    this.pixelsPerStep = 2,
  });
  final NumberInputController controller;
  final Widget child;
  final bool vertical;
  final double pixelsPerStep;
  @override
  State<SdkNumberScrubArea> createState() => _ScrubArea();
}

class _ScrubArea extends State<SdkNumberScrubArea> {
  NumberScrubSession? session;
  int? pointer;
  Offset origin = Offset.zero;
  bool dragged = false;
  void finish({bool click = false}) {
    pointer = null;
    session?.finish(focusOnClick: click, dragged: dragged);
    session = null;
  }

  @override
  void didUpdateWidget(SdkNumberScrubArea old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) finish();
  }

  @override
  void dispose() {
    finish();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MouseRegion(
    cursor: widget.vertical
        ? SystemMouseCursors.resizeUpDown
        : SystemMouseCursors.resizeLeftRight,
    child: Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (e) {
        if (e.buttons != 1 ||
            pointer != null ||
            SdkFieldSet.disabledOf(context)) {
          return;
        }
        session = widget.controller.beginScrub(
          pixelsPerStep: widget.pixelsPerStep,
        );
        if (session != null) {
          pointer = e.pointer;
          origin = e.position;
          dragged = false;
        }
      },
      onPointerMove: (e) {
        if (e.pointer != pointer) return;
        final offset = e.position - origin;
        dragged |= isDrag(offset.dx, offset.dy);
        session?.move(
          widget.vertical ? -e.delta.dy : e.delta.dx,
          size: HardwareKeyboard.instance.isShiftPressed
              ? NumberStep.large
              : HardwareKeyboard.instance.isAltPressed
              ? NumberStep.small
              : NumberStep.normal,
        );
      },
      onPointerUp: (e) {
        if (e.pointer == pointer) finish(click: true);
      },
      onPointerCancel: (e) {
        if (e.pointer == pointer) finish();
      },
      child: widget.child,
    ),
  );
}
