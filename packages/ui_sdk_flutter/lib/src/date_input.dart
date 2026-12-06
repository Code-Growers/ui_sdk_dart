import 'controller_form_field.dart';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'controller_view.dart';

/// A date typed in separate day, month and year segments.
class SdkDateInput extends StatelessWidget {
  const SdkDateInput({
    super.key,
    required this.controller,
    this.observe = true,
    required this.label,
    this.partLabel,
    this.style,
    this.invalidMessage = "Enter a valid value.",
    this.onSaved,
  });

  /// Registers the field for agent observation. A typed primitive that hosts
  /// the field observes it instead.
  final bool observe;
  final DateInputController controller;
  final String label, invalidMessage;
  final FormFieldSetter<String>? onSaved;
  final String Function(DatePart)? partLabel;
  final TextStyle? style;
  @override
  Widget build(BuildContext context) => ControllerView<String?>(
    controller: controller,
    bindObservation: observe
        ? (binding, registry) => binding.bind(
            registry,
            controller,
            component: controller.timeOnly ? 'time-input' : 'date-input',
            key: 'value',
            action: 'setValue',
            extraActions: () => {
              'clear': (args) => args.isEmpty && controller.setValue(null),
            },
            read: () => controller.value,
            write: controller.setValue,
            locked: () => controller.disabled || controller.readOnly,
            label: label,
          )
        : null,
    builder: () => ControllerFormField<String>(
      enabled: !controller.disabled,
      readValue: () => controller.value,
      validator: (_) =>
          !controller.disabled && !controller.readOnly && controller.invalid
          ? invalidMessage
          : null,
      onSaved: (_) => onSaved?.call(controller.value),
      resetController: controller.reset,
      builder: (field) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            label: label,
            container: true,
            explicitChildNodes: true,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < controller.parts.length; i++) ...[
                  _Segment(
                    key: ValueKey(controller.parts[i]),
                    c: controller,
                    part: controller.parts[i],
                    label:
                        partLabel?.call(controller.parts[i]) ??
                        controller.parts[i].name,
                    style: style ?? DefaultTextStyle.of(context).style,
                    hasNext: i + 1 < controller.parts.length,
                  ),
                  if (i + 1 < controller.parts.length)
                    ExcludeSemantics(child: Text(controller.separatorAfter(i))),
                ],
              ],
            ),
          ),
          if (field.errorText case final text?)
            Semantics(liveRegion: true, child: Text(text)),
        ],
      ),
    ),
  );
}

class _Segment extends StatefulWidget {
  const _Segment({
    super.key,
    required this.c,
    required this.part,
    required this.label,
    required this.style,
    required this.hasNext,
  });
  final DateInputController c;
  final DatePart part;
  final String label;
  final TextStyle style;
  final bool hasNext;
  @override
  State<_Segment> createState() => _SegmentState();
}

class _SegmentState extends State<_Segment> {
  late final editor = TextEditingController(text: widget.c.text(widget.part));
  late final focus = FocusNode(
    onKeyEvent: key,
    canRequestFocus: !widget.c.disabled,
  )..addListener(selectAll);
  void selectAll() {
    // Leaving a segment settles a digit still waiting for the next.
    if (!focus.hasFocus) widget.c.finish();
    if (focus.hasFocus) {
      editor.selection = TextSelection(
        baseOffset: 0,
        extentOffset: editor.text.length,
      );
    }
  }

  KeyEventResult key(FocusNode _, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final k = event.logicalKey;
    if (k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.numpadEnter) {
      // The form submits after Enter, so the waiting digit makes the value.
      widget.c.finish();
      return KeyEventResult.ignored;
    }
    if (k == LogicalKeyboardKey.arrowUp ||
        k == LogicalKeyboardKey.arrowDown ||
        k == LogicalKeyboardKey.home ||
        k == LogicalKeyboardKey.end) {
      widget.c.step(
        widget.part,
        k == LogicalKeyboardKey.arrowDown || k == LogicalKeyboardKey.home
            ? -1
            : 1,
        boundary: k == LogicalKeyboardKey.home || k == LogicalKeyboardKey.end,
      );
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.arrowRight) {
      focus.nextFocus();
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.arrowLeft) {
      focus.previousFocus();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void sync() {
    final text = widget.c.text(widget.part);
    if (editor.text != text) {
      editor.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    }
  }

  @override
  void didUpdateWidget(_Segment oldWidget) {
    super.didUpdateWidget(oldWidget);
    focus.canRequestFocus = !widget.c.disabled;
    sync();
  }

  @override
  void dispose() {
    focus.removeListener(selectAll);
    focus.dispose();
    editor.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c, p = widget.part, width = c.width(p);
    return Semantics(
      label: widget.label,
      enabled: !c.disabled,
      readOnly: c.readOnly,
      child: SizedBox(
        width: (widget.style.fontSize ?? 16) * (width + 1),
        child: EditableText(
          controller: editor,
          focusNode: focus,
          readOnly: c.readOnly || c.disabled,
          rendererIgnoresPointer: c.disabled,
          enableInteractiveSelection: !c.disabled,
          keyboardType: p == DatePart.dayPeriod
              ? TextInputType.text
              : TextInputType.number,
          style: widget.style,
          cursorColor: widget.style.color ?? const Color(0xff222222),
          backgroundCursorColor: const Color(0xff888888),
          inputFormatters: [
            if (p != DatePart.dayPeriod)
              FilteringTextInputFormatter.allow(
                // Separators come through, so a typed one moves on.
                RegExp(r'[\p{Nd}\s/.,:\-–]', unicode: true),
              ),
            LengthLimitingTextInputFormatter(width),
          ],
          onChanged: (text) {
            if (c.separatorTyped(p, text)) {
              sync();
              if (widget.hasNext) focus.nextFocus();
              return;
            }
            final accepted = c.edit(p, text);
            sync();
            if (accepted && text.length == width && widget.hasNext) {
              focus.nextFocus();
            }
          },
        ),
      ),
    );
  }
}

/// A time typed in separate hour, minute and optional second segments.
class SdkTimeInput extends SdkDateInput {
  const SdkTimeInput({
    super.key,
    required TimeInputController controller,
    super.observe,
    required super.label,
    super.style,
    super.onSaved,
    super.partLabel,
    super.invalidMessage,
  }) : super(controller: controller);
}
