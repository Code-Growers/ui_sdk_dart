import 'package:flutter/gestures.dart' show GestureBinding;

import 'controller_form_field.dart';

import 'package:flutter/services.dart';
import 'package:flutter/semantics.dart' show OrdinalSortKey;
import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'controller_view.dart';
import 'field.dart';

/// Chooses a value or range by dragging thumbs along a track.
class SdkSlider extends StatefulWidget {
  const SdkSlider({
    super.key,
    required this.controller,
    required this.thumbLabel,
    required this.thumbBuilder,
    required this.track,
    this.vertical = false,
    this.thumbAlignment = SliderThumbAlignment.center,
    this.disabled = false,
    this.readOnly = false,
    this.format,
    this.formatOptions,
    this.locale,
    this.restorationId,
    this.onSaved,
    this.observe = true,
  });

  /// Whether this reports the slider to agents itself. A component that is
  /// built from it can leave that out.
  final bool observe;
  final SliderController controller;
  final SliderThumbAlignment thumbAlignment;
  final String Function(int) thumbLabel;
  final String Function(double)? format;
  final NumberInputFormat? formatOptions;
  final Widget Function(int index, double value, bool focused) thumbBuilder;
  final String? locale, restorationId;
  final FormFieldSetter<List<double>>? onSaved;
  final Widget track;
  final bool vertical, disabled, readOnly;
  @override
  State<SdkSlider> createState() => _SliderState();
}

class _SliderState extends State<SdkSlider>
    with RestorationMixin, ControllerFormRestoration<SdkSlider> {
  final nodes = <int, FocusNode>{};
  SliderDrag? drag;
  late SliderTravel travel;
  int? pointer, keyThumb;
  List<double>? keyStart;
  SliderController get c => widget.controller;
  bool get disabled => widget.disabled || SdkFieldSet.disabledOf(context);
  bool get editable => !disabled && !widget.readOnly;
  bool get rtl =>
      !widget.vertical && Directionality.of(context) == TextDirection.rtl;
  @override
  String? get restorationId => widget.restorationId;
  @override
  String get serializedValue => c.formValue;
  @override
  void restoreValue(String saved) => c.restoreFormValue(saved);
  @override
  void initState() {
    super.initState();
    c.addListener(saveFormState);
  }

  @override
  void didUpdateWidget(SdkSlider old) {
    super.didUpdateWidget(old);
    if (old.controller != c) {
      old.controller.removeListener(saveFormState);
      c.addListener(saveFormState);
      saveFormState();
      drag = null;
      pointer = null;
      keyThumb = null;
      keyStart = null;
      for (final i in nodes.keys.where((i) => i >= c.length).toList()) {
        nodes.remove(i)!.dispose();
      }
    }
    finishIfLocked();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    finishIfLocked();
  }

  void finishIfLocked() {
    if (drag == null || editable) return;
    final session = drag!;
    drag = null;
    pointer = null;
    session.finish(
      scheduleCommit: (notify) =>
          WidgetsBinding.instance.addPostFrameCallback((_) => notify()),
    );
  }

  @override
  void dispose() {
    c.removeListener(saveFormState);
    for (final node in nodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  double target(Offset point) =>
      c.valueForFraction(travel.fractionAt(point.dx, point.dy));

  void begin(PointerDownEvent event, {int? thumb}) {
    if (!editable || pointer != null || event.buttons != 1) return;
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final thumbSize = widget.thumbAlignment == SliderThumbAlignment.edge
        ? nodes[thumb ?? 0]?.context?.size
        : null;
    travel = SliderTravel(
      start: 0,
      extent: widget.vertical ? box.size.height : box.size.width,
      vertical: widget.vertical,
      rtl: rtl,
      thumbExtent:
          (widget.vertical ? thumbSize?.height : thumbSize?.width) ?? 0,
    );
    final value = target(box.globalToLocal(event.position));
    drag = SliderDrag(c, value, thumb: thumb);
    pointer = event.pointer;
    setState(() {});
    nodes[drag!.focusedIndex]?.requestFocus();
  }

  void finishKey(int index) {
    if (keyThumb == index) {
      keyThumb = null;
      if (keyStart != null && c.changedFrom(keyStart!)) {
        c.commit(index, SliderReason.stepKey);
      }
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
          formatOptions: widget.formatOptions,
          locale:
              widget.locale ?? Localizations.maybeLocaleOf(context)?.toString(),
        );
    final increase = c.adjustedValue(i, v + c.step),
        decrease = c.adjustedValue(i, v - c.step);
    void adjust(SliderKey direction) {
      final before = c.values;
      c.key(i, direction, reason: SliderReason.accessibilityAdjust);
      if (c.changedFrom(before)) c.commit(i, SliderReason.accessibilityAdjust);
    }

    final alignment = widget.vertical
        ? Alignment(0, -position)
        : Alignment(rtl ? -position : position, 0);
    final centered = widget.thumbAlignment == SliderThumbAlignment.center;
    return FractionalTranslation(
      translation: centered
          ? Offset(alignment.x / 2, alignment.y / 2)
          : Offset.zero,
      child: Align(
        alignment: centered ? Alignment.center : alignment,
        child: Semantics(
          slider: true,
          sortKey: OrdinalSortKey(i.toDouble()),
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
                setState(() {});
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
      ),
    );
  }

  Iterable<int> get thumbPaintOrder sync* {
    final active = drag?.focusedIndex, last = c.lastChangedThumb;
    for (var i = 0; i < c.length; i++) {
      if (i != active && i != last) yield i;
    }
    if (last != null && last != active) yield last;
    if (active != null && active < c.length) yield active;
  }

  void finish(int id) {
    if (pointer == id) {
      pointer = null;
      final session = drag;
      drag = null;
      setState(() {});
      session?.finish();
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
        widget.observe ? registry : null,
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
      builder: () => Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: begin,
        onPointerMove: (e) {
          if (pointer != e.pointer || !editable) return;
          final old = drag?.index;
          drag?.updateFraction(
            travel.fractionAt(e.localPosition.dx, e.localPosition.dy),
          );
          if (old != drag?.index) {
            setState(() {});
            nodes[drag?.focusedIndex]?.requestFocus();
          }
        },
        onPointerUp: (e) => finish(e.pointer),
        onPointerCancel: (e) => finish(e.pointer),
        child: FocusTraversalGroup(
          policy: OrderedTraversalPolicy(),
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              widget.track,
              for (final i in thumbPaintOrder)
                FocusTraversalOrder(
                  key: ValueKey(i),
                  order: NumericFocusOrder(i.toDouble()),
                  child: thumb(i),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
