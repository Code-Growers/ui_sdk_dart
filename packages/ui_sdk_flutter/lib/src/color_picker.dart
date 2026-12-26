import 'primitive.dart' show SdkObservationScope;

import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'control.dart';
import 'host_privacy.dart';
import 'slider.dart';

/// Picks a color from an area, sliders and text fields, in any of the supported
/// color spaces.
class SdkColorPicker extends StatefulWidget {
  const SdkColorPicker({
    super.key,
    required this.label,
    required this.controller,
    this.observe = true,
    this.swatches = const [],
    this.sampleColor,
    this.eyeDropperLabel = 'Pick a screen color',
  });
  final String label;

  /// Registers the picker for agent observation. A typed primitive that hosts
  /// the picker observes it instead.
  final bool observe;
  final ColorPickerController controller;
  final List<String> swatches;
  final String eyeDropperLabel;
  final Future<String?> Function()? sampleColor;
  @override
  State<SdkColorPicker> createState() => _Picker();
}

class _Picker extends State<SdkColorPicker> {
  ColorPickerController get c => widget.controller;
  final focus = FocusNode();
  late final input = TextEditingController(text: c.value);
  final sliders = <PickerChannel, SliderController>{};
  final observation = ValueObservationBinding<String>();
  int? pointer;
  int sampleGeneration = 0;
  bool sampling = false;
  Future<void> sample(Future<String?> Function() pick) async {
    if (sampling || c.disabled || c.readOnly) return;
    final generation = ++sampleGeneration, owner = c;
    setState(() => sampling = true);
    try {
      final hex = await pick();
      if (mounted &&
          sampleGeneration == generation &&
          hex != null &&
          identical(owner, c)) {
        c.setText(hex, reason: ColorReason.eyeDropper);
      }
    } finally {
      if (mounted && sampleGeneration == generation) {
        setState(() => sampling = false);
      }
    }
  }

  PickerChannel? writing;
  SliderController slider(PickerChannel ch) => sliders.putIfAbsent(
    ch,
    () => SliderController(
      max: c.maximum(ch),
      step: c.step(ch),
      initial: [c.channelValue(ch)],
      onChange: (change) {
        if (change.reason == SliderReason.imperative) return;
        writing = ch;
        try {
          if (!c.channel(
                ch,
                change.value.first,
                reason: change.reason == SliderReason.stepKey
                    ? ColorReason.key
                    : ColorReason.drag,
                finish: false,
              ) ||
              c.controlled) {
            change.cancel();
          }
        } finally {
          writing = null;
        }
      },
      onCommit: (change) => c.commit(
        change.reason == SliderReason.stepKey
            ? ColorReason.key
            : ColorReason.drag,
      ),
    ),
  );
  void sync() {
    if (input.text != c.value) {
      input.value = TextEditingValue(
        text: c.value,
        selection: TextSelection.collapsed(offset: c.value.length),
      );
    }
    for (final e in sliders.entries) {
      if (e.key != writing || c.controlled) {
        e.value.syncValues([c.channelValue(e.key)]);
      }
    }
    setState(() {});
  }

  @override
  void initState() {
    super.initState();
    c.addListener(sync);
  }

  @override
  void didUpdateWidget(SdkColorPicker old) {
    super.didUpdateWidget(old);
    if (old.controller != c) {
      sampleGeneration++;
      sampling = false;
      pointer = null;
      sliders.clear();
      old.controller.removeListener(sync);
      c.addListener(sync);
      sync();
    }
  }

  @override
  void dispose() {
    observation.dispose();
    c.removeListener(sync);
    input.dispose();
    focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    c.bindObservation(
      observation,
      widget.observe
          ? SdkObservationScope.of(context, placement: observation)
          : null,
      label: widget.label,
    );
    return Semantics(
      container: true,
      label: widget.label,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 100,
            child: LayoutBuilder(
              builder: (_, box) {
                void sample(Offset p) =>
                    c.area(p.dx / box.maxWidth, p.dy / box.maxHeight);
                void finish(int id) {
                  if (pointer == id) {
                    pointer = null;
                    c.commit(ColorReason.drag);
                  }
                }

                return Listener(
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: (e) {
                    if (pointer != null || c.readOnly || c.disabled) return;
                    pointer = e.pointer;
                    c.begin();
                    sample(e.localPosition);
                  },
                  onPointerMove: (e) {
                    if (pointer == e.pointer) sample(e.localPosition);
                  },
                  onPointerUp: (e) => finish(e.pointer),
                  onPointerCancel: (e) => finish(e.pointer),
                  child: CustomPaint(
                    painter: _PickerPlane(c),
                    child: Align(
                      alignment: Alignment(
                        c.channelValue(c.xAxis) / c.maximum(c.xAxis) * 2 - 1,
                        1 - c.channelValue(c.yAxis) / c.maximum(c.yAxis) * 2,
                      ),
                      child: const Text(
                        '○',
                        style: TextStyle(color: Color(0xffffffff)),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          for (final ch in c.channels)
            SizedBox(
              height: 30,
              child: SdkSlider(
                controller: slider(ch),
                observe: widget.observe || HostPrivacy.of(context) != null,
                thumbLabel: (_) => ch.name,
                disabled: c.disabled,
                readOnly: c.readOnly,
                thumbBuilder: (_, v, focused) => Text(
                  '${ch.name} ${v.toStringAsFixed(ch == PickerChannel.chroma
                      ? 3
                      : c.step(ch) < 1
                      ? 1
                      : 0)}',
                ),
                track: const ColoredBox(color: Color(0x11000000)),
              ),
            ),
          Semantics(
            label: 'Color value',
            child: EditableText(
              controller: input,
              focusNode: focus,
              readOnly: c.readOnly || c.disabled,
              style: DefaultTextStyle.of(context).style,
              cursorColor: const Color(0xff222222),
              backgroundCursorColor: const Color(0xff888888),
              onSubmitted: (text) {
                c.setText(text);
                sync();
              },
            ),
          ),
          if (widget.sampleColor case final pick?)
            SdkActionControl(
              button: true,
              label: widget.eyeDropperLabel,
              activate: c.disabled || c.readOnly || sampling
                  ? null
                  : () => sample(pick),
              child: Text(widget.eyeDropperLabel),
            ),
          Wrap(
            children: [
              for (final s in widget.swatches)
                SdkActionControl(
                  button: true,
                  label: switch (SdkColor.parse(s)) {
                    final color? => describeColor(color),
                    null => s,
                  },
                  selected: c.matches(s),
                  activate: c.disabled || c.readOnly
                      ? null
                      : () => c.setText(s, reason: ColorReason.swatch),
                  child: Text(s),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PickerPlane extends CustomPainter {
  _PickerPlane(this.controller)
    : state = (
        controller.space,
        controller.channelValue(controller.sliderAxis),
      );
  final ColorPickerController controller;
  final (SdkColorSpace, double) state;
  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    if (controller.space == SdkColorSpace.hsv) {
      final bounds = Offset.zero & size;
      final hue = PickerColor.hsv(controller.color.hue, 1, 1).hex;
      final end = Color(0xff000000 | int.parse(hue.substring(1), radix: 16));
      canvas.drawRect(
        bounds,
        Paint()
          ..shader = LinearGradient(colors: [const Color(0xffffffff), end])
              .createShader(bounds),
      );
      canvas.drawRect(
        bounds,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x00000000), Color(0xff000000)],
          ).createShader(bounds),
      );
      return;
    }
    const bands = 24;
    final paint = Paint();
    for (var y = 0; y < bands; y++) {
      final rect = Rect.fromLTWH(
        0,
        size.height * y / bands,
        size.width,
        size.height / bands + .5,
      );
      final colors = [
        for (var x = 0; x <= 8; x++)
          Color(
            0xff000000 |
                int.parse(
                  controller
                      .areaColorAt(x / 8, y / (bands - 1))
                      .hex
                      .substring(1, 7),
                  radix: 16,
                ),
          ),
      ];
      paint.shader = LinearGradient(
        colors: colors,
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
      ).createShader(rect);
      canvas.drawRect(rect, paint);
    }
  }

  @override
  bool shouldRepaint(_PickerPlane old) =>
      old.state != state || old.controller != controller;
}
