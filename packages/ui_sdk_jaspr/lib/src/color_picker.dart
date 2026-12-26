import 'input_event.dart' show isKeyEvent;
import 'client_render.dart';
import 'fieldset_state.dart';
import 'pointer_position.dart';
import 'primitive.dart' show SdkObservationScope;
import 'eye_dropper_stub.dart'
    if (dart.library.js_interop) 'eye_dropper_web.dart';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

class SdkColorPicker extends StatefulComponent {
  const SdkColorPicker({
    super.key,
    required this.id,
    required this.label,
    required this.controller,
    this.observe = true,
    this.swatches = const [],
    this.sampleColor,
    this.eyeDropperLabel = 'Pick a screen color',
    this.name,
    this.form,
  });
  final String id, label;
  final String? name, form;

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

class _Picker extends State<SdkColorPicker> with FieldsetState<SdkColorPicker> {
  final root = GlobalNodeKey<web.HTMLElement>();
  @override
  web.HTMLElement? get fieldsetControl => root.currentNode;
  bool get disabled => c.disabled || fieldsetDisabled;
  @override
  void onFieldsetDisabledChanged(bool disabled) {
    if (!disabled || pointer == null) return;
    pointer = null;
    c.commit(ColorReason.drag);
  }

  ColorPickerController get c => component.controller;
  final observation = ValueObservationBinding<String>();
  int? pointer;
  int sampleGeneration = 0;
  bool sampling = false, nativePicker = false;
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

  late final reset = ((web.Event e) {
    final form = (web.document.getElementById(
      '${component.id}-value',
    ) as web.HTMLInputElement?)?.form;
    if (form != null && e.target == form) c.reset();
  }).toJS;
  void update() => setState(() {});
  @override
  void initState() {
    super.initState();
    if (rendersOnClient(context)) c.addListener(update);
    if (kIsWeb) {
      context.binding.addPostFrameCallback(() {
        if (mounted && eyeDropperAvailable) setState(() => nativePicker = true);
      });
    }
    if (kIsWeb) web.document.addEventListener('reset', reset);
  }

  @override
  void didUpdateComponent(SdkColorPicker old) {
    super.didUpdateComponent(old);
    if (old.controller != c) {
      sampleGeneration++;
      sampling = false;
      // A drag on the area or a slider ends with the controller it began on,
      // committing what it moved, as a picker turning read-only cancels it.
      pointer = null;
      old.controller.commit(ColorReason.drag);
      old.controller.removeListener(update);
      if (rendersOnClient(context)) c.addListener(update);
    }
  }

  @override
  void dispose() {
    observation.dispose();
    c.removeListener(update);
    if (kIsWeb) web.document.removeEventListener('reset', reset);
    super.dispose();
  }

  void area(web.PointerEvent e) {
    final r = (e.currentTarget as web.Element).getBoundingClientRect();
    if (r.width > 0 && r.height > 0) {
      c.area(
        (e.viewportX - r.left) / r.width,
        (e.viewportY - r.top) / r.height,
      );
    }
  }

  @override
  Component build(BuildContext context) {
    c.bindObservation(
      observation,
      component.observe
          ? SdkObservationScope.of(context, placement: observation)
          : null,
      label: component.label,
    );
    final w = component, color = c.color;
    final x = c.channelValue(c.xAxis) / c.maximum(c.xAxis),
        y = 1 - c.channelValue(c.yAxis) / c.maximum(c.yAxis);
    final background = c.space == SdkColorSpace.hsv
        ? 'linear-gradient(to top,#000,transparent),linear-gradient(to right,#fff,hsl(${color.hue} 100% 50%))'
        : [
            for (var i = 0; i < 24; i++)
              'linear-gradient(to right,${[for (var j = 0; j <= 8; j++) c.areaColorAt(j / 8, i / 23).format(c.space)].join(',')}) 0 ${100 * i / 23}% / 100% 4.4% no-repeat',
          ].join(',');
    return div(
      key: root,
      id: w.id,
      attributes: {
        'role': 'group',
        'aria-label': w.label,
        'data-slot': 'color-picker-root',
      },
      [
        div(
          attributes: {
            'data-slot': 'color-picker-area',
            'aria-label': '${c.xAxis.name} and ${c.yAxis.name}',
            'role': 'slider',
            'aria-valuemin': '0',
            'aria-valuemax': '${c.maximum(c.xAxis)}',
            'aria-valuenow': '${c.channelValue(c.xAxis)}',
            'aria-valuetext':
                '${c.xAxis.name} ${c.channelValue(c.xAxis)}, ${c.yAxis.name} ${c.channelValue(c.yAxis)}',
            'aria-readonly': c.readOnly.toString(),
            'aria-disabled': disabled.toString(),
            'tabindex': disabled ? '-1' : '0',
            'style':
                'position:relative;height:8rem;touch-action:none;background:$background',
          },
          events: {
            // WebKit gives a tap's click to a nearby clickable node unless the
            // surface under the finger listens for clicks.
            'click': (_) {},
            'pointerdown': (event) {
              final e = event as web.PointerEvent;
              if (pointer != null || disabled || c.readOnly || e.button != 0) {
                return;
              }
              pointer = e.pointerId;
              capturePointer((e.currentTarget as web.Element), e.pointerId);
              c.begin();
              area(e);
            },
            'pointermove': (event) {
              final e = event as web.PointerEvent;
              if (pointer == e.pointerId) area(e);
            },
            for (final name in [
              'pointerup',
              'pointercancel',
              'lostpointercapture',
            ])
              name: (event) {
                if (pointer != (event as web.PointerEvent).pointerId) return;
                pointer = null;
                c.commit(ColorReason.drag);
              },
            'keydown': (event) {
              // A keydown with no key, like the one autofill sends, isn't a key.
              if (!isKeyEvent(event)) return;
              final e = event as web.KeyboardEvent;
              final axis = switch (e.key) {
                'ArrowLeft' || 'ArrowRight' => c.xAxis,
                'ArrowUp' || 'ArrowDown' => c.yAxis,
                _ => null,
              };
              if (axis != null && !disabled && !c.readOnly) {
                e.preventDefault();
                // A held key commits once, when it comes up.
                c.holdKey();
                c.channel(
                  axis,
                  c.channelValue(axis) +
                      c.step(axis) *
                          (e.shiftKey ? 10 : 1) *
                          (['ArrowUp', 'ArrowRight'].contains(e.key) ? 1 : -1),
                  finish: false,
                );
              }
            },
            'keyup': (_) => c.releaseKey(),
            'focusout': (_) => c.releaseKey(),
          },
          [
            span(
              attributes: {
                'data-slot': 'color-picker-thumb',
                'style':
                    'position:absolute;left:${x * 100}%;top:${y * 100}%;transform:translate(-50%,-50%);border:2px solid white;box-shadow:0 0 0 1px black;border-radius:50%;width:.65rem;height:.65rem',
              },
              [],
            ),
          ],
        ),
        for (final axis in [c.sliderAxis, PickerChannel.alpha])
          label([
            .text(axis.name),
            input(
              type: InputType.range,
              disabled: c.disabled,
              value: '${c.channelValue(axis)}',
              attributes: {
                'min': '0',
                'max': '${c.maximum(axis)}',
                'step': '${c.step(axis)}',
                'aria-readonly': c.readOnly.toString(),
                'data-channel': axis.name,
                'style': [
                  '--color-slider-background:${c.channelGradient(axis)}',
                  if (c.channelSpectrum(axis) case final spectrum?)
                    '--color-slider-spectrum:$spectrum',
                ].join(';'),
              },
              events: {
                'input': (e) {
                  final el = e.target as web.HTMLInputElement;
                  c.channel(
                    axis,
                    el.valueAsNumber,
                    reason: ColorReason.drag,
                    finish: false,
                  );
                  el.value = '${c.channelValue(axis)}';
                },
                // A native range changes on each key repeat; a held key
                // commits once, when it comes up.
                'keydown': (e) {
                  if (isKeyEvent(e) &&
                      _rangeKeys.contains((e as web.KeyboardEvent).key) &&
                      !c.disabled &&
                      !c.readOnly) {
                    c.holdKey();
                  }
                },
                'change': (_) {
                  if (!c.keyHeld) c.commit(ColorReason.drag);
                },
                'keyup': (_) => c.releaseKey(),
                'blur': (_) => c.releaseKey(),
              },
            ),
          ]),
        label([
          .text('Color value'),
          input(
            id: '${w.id}-text',
            type: InputType.text,
            value: c.value,
            disabled: c.disabled,
            attributes: {if (c.readOnly) 'readonly': ''},
            events: {
              'change': (e) {
                final field = e.target as web.HTMLInputElement;
                c.setText(field.value);
                field.value = c.value;
              },
            },
          ),
        ]),
        if (w.sampleColor != null || nativePicker)
          button(
            type: ButtonType.button,
            disabled: c.disabled || c.readOnly || sampling,
            attributes: {'data-slot': 'color-picker-eye-dropper'},
            onClick: () => sample(w.sampleColor ?? pickScreenColor),
            [.text(w.eyeDropperLabel)],
          ),
        for (final s in w.swatches)
          button(
            type: ButtonType.button,
            disabled: c.disabled,
            attributes: {
              'aria-label': switch (SdkColor.parse(s)) {
                final color? => describeColor(color),
                null => s,
              },
              'aria-pressed': (c.matches(s)).toString(),
              // Only a color reaches the style, never other declarations.
              if (SdkColor.parse(s) != null) 'style': '--color-picker-color:$s',
            },
            onClick: () => c.setText(s, reason: ColorReason.swatch),
            [.text(s)],
          ),
        input(
          id: '${w.id}-value',
          type: InputType.hidden,
          name: w.name,
          value: c.value,
          disabled: c.disabled,
          attributes: {if (w.form != null) 'form': w.form!},
        ),
      ],
    );
  }
}

const _rangeKeys = {
  'ArrowLeft',
  'ArrowRight',
  'ArrowUp',
  'ArrowDown',
  'PageUp',
  'PageDown',
  'Home',
  'End',
};
