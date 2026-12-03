import 'package:flutter/gestures.dart' show GestureBinding;

import 'controller_form_field.dart';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'controller_view.dart';
import 'field.dart';

class SdkSlider extends StatefulWidget {
  const SdkSlider({
    super.key,
    required this.controller,
    required this.thumbLabel,
    required this.thumbBuilder,
    required this.track,
    this.vertical = false,
    this.disabled = false,
    this.readOnly = false,
    this.format,
    this.locale,
    this.onSaved,
  });
  final SliderController controller;
  final String Function(int) thumbLabel;
  final String Function(double)? format;
  final Widget Function(int index, double value, bool focused) thumbBuilder;
  final String? locale;
  final FormFieldSetter<List<double>>? onSaved;
  final Widget track;
  final bool vertical, disabled, readOnly;
  @override
  State<SdkSlider> createState() => _SliderState();
}

class _SliderState extends State<SdkSlider> {
  final nodes = <int, FocusNode>{};
  SliderDrag? drag;
  int? pointer, keyThumb;
  List<double>? keyStart;
  SliderController get c => widget.controller;
  bool get disabled => widget.disabled || SdkFieldSet.disabledOf(context);
  bool get editable => !disabled && !widget.readOnly;
  bool get rtl =>
      !widget.vertical && Directionality.of(context) == TextDirection.rtl;
  @override
  void didUpdateWidget(SdkSlider old) {
    super.didUpdateWidget(old);
    if (old.controller != c) {
      drag = null;
      pointer = null;
      keyThumb = null;
      for (final i in nodes.keys.where((i) => i >= c.length).toList()) {
        nodes.remove(i)!.dispose();
      }
    }
  }

  @override
  void dispose() {
    for (final node in nodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  double target(Offset point, Size size) {
    final portion = widget.vertical
        ? 1 - point.dy / size.height
        : rtl
        ? 1 - point.dx / size.width
        : point.dx / size.width;
    return c.valueForFraction(portion.isFinite ? portion : 0);
  }

  void begin(PointerDownEvent event, {int? thumb}) {
    if (!editable || pointer != null || event.buttons != 1) return;
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final value = target(box.globalToLocal(event.position), box.size);
    drag = SliderDrag(c, value, thumb: thumb);
    pointer = event.pointer;
    nodes[drag!.focusedIndex]?.requestFocus();
  }

  void finishKey(int index) {
    if (keyThumb == index) {
      keyThumb = null;
      if (keyStart != null && !c.matches(keyStart!))
        c.commit(index, SliderReason.stepKey);
      keyStart = null;
    }
  }

  Widget thumb(int i) {
    final node = nodes.putIfAbsent(i, FocusNode.new);
    final v = c.valueAt(i), position = c.fraction(i) * 2 - 1;
    final (lo, hi) = c.bounds(i);
    String format(double value) =>
        widget.format?.call(value) ??
        c.formatValue(
          value,
          locale:
              widget.locale ?? Localizations.maybeLocaleOf(context)?.toString(),
        );
    final increase = c.adjustedValue(i, v + c.step),
        decrease = c.adjustedValue(i, v - c.step);
    void adjust(SliderKey direction) {
      final before = c.values;
      c.key(i, direction, reason: SliderReason.accessibilityAdjust);
      if (!c.matches(before)) c.commit(i, SliderReason.accessibilityAdjust);
    }

    return Align(
      alignment: widget.vertical
          ? Alignment(0, -position)
          : Alignment(rtl ? -position : position, 0),
      child: Semantics(
        slider: true,
        enabled: !disabled,
        readOnly: widget.readOnly,
        label: widget.thumbLabel(i),
        value: format(v),
        increasedValue: editable && v < hi ? format(increase) : null,
        decreasedValue: editable && v > lo ? format(decrease) : null,
        onIncrease: editable && v < hi ? () => adjust(SliderKey.up) : null,
        onDecrease: editable && v > lo ? () => adjust(SliderKey.down) : null,
        child: Focus(
          focusNode: node,
          canRequestFocus: !disabled,
          onFocusChange: (focused) {
            if (!focused) finishKey(i);
            if (mounted) setState(() {});
          },
          onKeyEvent: (_, event) {
            if (event is KeyDownEvent &&
                event.logicalKey == LogicalKeyboardKey.escape &&
                editable &&
                drag != null) {
              final session = drag!, id = pointer!;
              drag = null;
              pointer = null;
              GestureBinding.instance.cancelPointer(id);
              session.cancel();
              return KeyEventResult.handled;
            }
            final key = {
              LogicalKeyboardKey.arrowLeft: SliderKey.left,
              LogicalKeyboardKey.arrowRight: SliderKey.right,
              LogicalKeyboardKey.arrowUp: SliderKey.up,
              LogicalKeyboardKey.arrowDown: SliderKey.down,
              LogicalKeyboardKey.pageUp: SliderKey.pageUp,
              LogicalKeyboardKey.pageDown: SliderKey.pageDown,
              LogicalKeyboardKey.home: SliderKey.home,
              LogicalKeyboardKey.end: SliderKey.end,
            }[event.logicalKey];
            if (key == null || !editable) return KeyEventResult.ignored;
            if (event is KeyUpEvent) {
              finishKey(i);
            } else {
              keyStart ??= c.values;
              if (c.key(
                i,
                key,
                rtl: rtl,
                vertical: widget.vertical,
                shift: HardwareKeyboard.instance.isShiftPressed,
              )) {
                keyThumb = i;
              }
            }
            return KeyEventResult.handled;
          },
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: (event) => begin(event, thumb: i),
            child: widget.thumbBuilder(i, v, node.hasFocus),
          ),
        ),
      ),
    );
  }

  void finish(int id) {
    if (pointer == id) {
      pointer = null;
      drag?.finish();
      drag = null;
    }
  }

  @override
  Widget build(BuildContext context) => ControllerFormField<List<double>>(
    readValue: () => c.values,
    enabled: !disabled,
    onSaved: (_) => widget.onSaved?.call(c.values),
    resetController: c.reset,
    builder: (_) => ControllerView<List<double>>(
      controller: c,
      bindObservation: (binding, registry) => binding.bind(
        registry,
        c,
        component: 'slider',
        key: 'values',
        action: 'setValues',
        read: () => c.values,
        write: (values) =>
            values.length == c.length &&
            values.indexed.every(
              (e) =>
                  e.$2.isFinite &&
                  e.$2 >= c.min &&
                  e.$2 <= c.max &&
                  (e.$1 == 0 || e.$2 >= values[e.$1 - 1]),
            ) &&
            c.setValues(values),
        locked: () => !editable,
        label: widget.thumbLabel(0),
      ),
      builder: () => LayoutBuilder(
        builder: (context, box) {
          return Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: begin,
            onPointerMove: (e) {
              if (pointer != e.pointer || !editable) return;
              final size = context.size;
              if (size == null) return;
              final old = drag?.index;
              drag?.update(target(e.localPosition, size));
              if (old != drag?.index) nodes[drag?.focusedIndex]?.requestFocus();
            },
            onPointerUp: (e) => finish(e.pointer),
            onPointerCancel: (e) => finish(e.pointer),
            child: Stack(
              alignment: Alignment.center,
              children: [
                widget.track,
                for (var i = 0; i < c.length; i++) thumb(i),
              ],
            ),
          );
        },
      ),
    ),
  );
}
