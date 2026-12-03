import 'controller_form_field.dart';
import 'primitive.dart';
import 'dart:async';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'control.dart';
import 'field.dart';

class SdkNumberInput extends StatefulWidget {
  const SdkNumberInput({
    super.key,
    required this.controller,
    required this.label,
    this.required = false,
    this.onSaved,
    this.validator,
    this.requiredMessage = "Enter a number.",
    this.incrementLabel = 'Increase',
    this.decrementLabel = 'Decrease',
    this.scrubLabel,
    this.verticalScrub = false,
    this.pixelsPerStep = 2,
  }) : assert(pixelsPerStep > 0);
  final NumberInputController controller;
  final String label, incrementLabel, decrementLabel;
  final bool required;
  final FormFieldSetter<double>? onSaved;
  final FormFieldValidator<double>? validator;
  final String requiredMessage;
  final String? scrubLabel;
  final bool verticalScrub;
  final double pixelsPerStep;
  @override
  State<SdkNumberInput> createState() => _NumberState();
}

class _NumberState extends State<SdkNumberInput> {
  final observation = ValueObservationBinding<double?>();

  NumberInputController get c => widget.controller;
  final node = FocusNode();
  final field = GlobalKey<FormFieldState<double>>();
  bool resetting = false;
  bool get disabled => c.disabled || SdkFieldSet.disabledOf(context);

  late final editor = TextEditingController(text: c.text);
  int request = 0;
  Timer? wheel, repeat;

  NumberStep get size => HardwareKeyboard.instance.isShiftPressed
      ? NumberStep.large
      : HardwareKeyboard.instance.isAltPressed
      ? NumberStep.small
      : NumberStep.normal;
  void sync() {
    if (!resetting && field.currentState?.value != c.value)
      field.currentState?.didChange(c.value);
    if (request != c.focusRequest) {
      request = c.focusRequest;
      node.requestFocus();
      editor.selection = TextSelection(
        baseOffset: 0,
        extentOffset: editor.text.length,
      );
    }
    if (editor.text != c.text)
      editor.value = TextEditingValue(
        text: c.text,
        selection: TextSelection.collapsed(offset: c.text.length),
      );
    if (mounted) setState(() {});
  }

  void focusChanged() {
    if (!node.hasFocus) c.commitText();
  }

  @override
  void initState() {
    super.initState();
    request = c.focusRequest;
    c.addListener(sync);
    node.addListener(focusChanged);
  }

  @override
  void didUpdateWidget(SdkNumberInput old) {
    super.didUpdateWidget(old);
    if (old.controller != c) {
      old.controller.removeListener(sync);
      wheel?.cancel();
      repeat?.cancel();
      request = c.focusRequest;
      c.addListener(sync);
      sync();
    }
  }

  @override
  void dispose() {
    observation.dispose();
    wheel?.cancel();
    repeat?.cancel();
    c.removeListener(sync);
    node.removeListener(focusChanged);
    node.dispose();
    editor.dispose();
    super.dispose();
  }

  void step(int direction) => c.stepBy(
    direction,
    size: size,
    reason: direction > 0
        ? NumberInputReason.incrementPress
        : NumberInputReason.decrementPress,
  );
  void release() {
    repeat?.cancel();
    c.endInteraction();
  }

  Widget button(int direction) {
    final enabled = !disabled && c.canStep(direction);
    return GestureDetector(
      excludeFromSemantics: true,
      onLongPressStart: enabled
          ? (_) {
              step(direction);
              repeat = Timer.periodic(const Duration(milliseconds: 70), (
                timer,
              ) {
                if (c.canStep(direction)) {
                  step(direction);
                } else {
                  timer.cancel();
                }
              });
            }
          : null,
      onLongPressEnd: (_) => release(),
      onLongPressCancel: release,
      child: SdkActionControl(
        label: direction > 0 ? widget.incrementLabel : widget.decrementLabel,
        button: true,
        activate: enabled
            ? () {
                step(direction);
                release();
              }
            : null,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Text(direction > 0 ? '+' : '−'),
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
                          e.scrollDelta.dx.abs() > e.scrollDelta.dy.abs())
                        return;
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
                        if (name == null) return KeyEventResult.ignored;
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
                            inputFormatters: [
                              TextInputFormatter.withFunction(
                                (old, next) =>
                                    !next.composing.isCollapsed ||
                                        c.acceptsDraft(next.text)
                                    ? next
                                    : old,
                              ),
                            ],
                            keyboardType: TextInputType.numberWithOptions(
                              signed: c.min < 0,
                              decimal: true,
                            ),
                            style: DefaultTextStyle.of(context).style,
                            cursorColor: const Color(0xff222222),
                            backgroundCursorColor: const Color(0xff777777),
                            onChanged: (text) {
                              if (!editor.value.composing.isValid ||
                                  editor.value.composing.isCollapsed)
                                c.type(text);
                            },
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
  double travel = 0;
  void finish({bool click = false}) {
    pointer = null;
    session?.finish(focusOnClick: click && travel < 4);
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
            SdkFieldSet.disabledOf(context))
          return;
        session = widget.controller.beginScrub(
          pixelsPerStep: widget.pixelsPerStep,
        );
        if (session != null) {
          pointer = e.pointer;
          travel = 0;
        }
      },
      onPointerMove: (e) {
        if (e.pointer != pointer) return;
        travel += e.delta.distance;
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
