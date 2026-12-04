import 'number_form_events.dart';
import 'pointer_position.dart';
import 'input_event.dart';
import 'drag_session.dart' show DragClickGuard;

import 'dart:async';

import 'package:universal_web/js_interop.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:universal_web/web.dart' as web;
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'controller_view.dart';
import 'fieldset_state.dart';
import 'dom_tree.dart' show pageLocale;
import 'part_styles.dart' show ensureSliderEdgeStyle;

class SdkSlider extends StatefulComponent {
  const SdkSlider({
    super.key,
    required this.id,
    required this.controller,
    required this.thumbLabel,
    this.name,
    this.form,
    this.vertical = false,
    this.thumbAlignment = SliderThumbAlignment.center,
    bool? rtl,
    this.disabled = false,
    this.readOnly = false,
    this.required = false,
    this.format,
    this.formatOptions,
    this.thumbInputId,
    this.showValue = false,
    this.locale,
  }) : _rtl = rtl;
  final bool? _rtl;

  /// Explicit horizontal direction. Omitting it inherits the surrounding direction.
  bool get rtl => _rtl ?? false;
  final String id;
  final String? name, form, thumbInputId, locale;
  final bool showValue;
  final SliderController controller;
  final SliderThumbAlignment thumbAlignment;
  final String Function(int) thumbLabel;
  final String Function(double)? format;
  final NumberInputFormat? formatOptions;
  final bool vertical, disabled, readOnly, required;
  @override
  State<SdkSlider> createState() => _SliderState();
}

class _SliderState extends State<SdkSlider> with FieldsetState<SdkSlider> {
  final rootKey = GlobalNodeKey<web.HTMLElement>();
  String? inheritedLocale;
  final formInput = GlobalNodeKey<web.HTMLInputElement>();
  final clickGuard = DragClickGuard();
  SliderDrag? drag;
  web.Element? captureTarget;
  late SliderTravel travel;
  int? pointer, keyThumb;
  SliderController get c => component.controller;
  bool get editable => !component.disabled && !component.readOnly;
  List<double>? keyStart;
  String thumbId(int i) =>
      (i == 0 ? component.thumbInputId : null) ?? '${component.id}-thumb-$i';
  web.HTMLInputElement? inputAt(int i) =>
      rootKey.currentNode?.querySelector('[data-thumb="$i"] > input')
          as web.HTMLInputElement?;
  @override
  web.HTMLElement? get fieldsetControl => inputAt(0);

  @override
  void onFieldsetDisabledChanged(bool disabled) {
    if (disabled) detachDrag()?.finish();
  }

  SliderDrag? detachDrag() {
    final session = drag, id = pointer, root = captureTarget;
    drag = null;
    pointer = null;
    captureTarget = null;
    if (id != null && root?.hasPointerCapture(id) == true) {
      root!.releasePointerCapture(id);
    }
    return session;
  }

  bool get interactive => editable && inputAt(0)?.matches(':disabled') != true;
  String format(double v) =>
      component.format?.call(v) ??
      c.formatValue(
        v,
        locale: component.locale ?? inheritedLocale,
        formatOptions: component.formatOptions,
      );

  void refreshEnvironment() {
    if (!mounted) return;
    final root = rootKey.currentNode;
    if (root == null) return;
    if (component.thumbAlignment == SliderThumbAlignment.edge) {
      ensureSliderEdgeStyle(root);
    }
    final locale = component.locale == null ? pageLocale(root) : null;
    if (locale != inheritedLocale) setState(() => inheritedLocale = locale);
  }

  void syncInputs() {
    for (var i = 0; i < c.length; i++) {
      final el = inputAt(i);
      if (el != null) el.value = c.valueAt(i).toString();
    }
  }

  void formEvent(SliderController owner, NumberFormEvent event) =>
      dispatchNumberFormEvent(
        formInput,
        event,
        () => mounted && c == owner ? owner.formValue : null,
      );

  late final reset = ((web.Event event) {
    final first = inputAt(0), owner = c;
    if (first == null || event.target != first.form) return;
    Timer.run(() {
      if (!mounted ||
          event.defaultPrevented ||
          c != owner ||
          inputAt(0) != first ||
          event.target != first.form)
        return;
      owner.reset();
      syncInputs();
    });
  }).toJS;
  @override
  void initState() {
    super.initState();
    if (kIsWeb) {
      web.document.addEventListener('reset', reset, true.toJS);
      context.binding.addPostFrameCallback(refreshEnvironment);
    }
  }

  @override
  void didUpdateComponent(SdkSlider old) {
    super.didUpdateComponent(old);
    if (kIsWeb) context.binding.addPostFrameCallback(refreshEnvironment);
    if (old.controller != c || !editable) {
      final session = detachDrag();
      if (old.controller == c)
        session?.finish(scheduleCommit: scheduleMicrotask);
      keyStart = null;
      keyThumb = null;
    }
  }

  @override
  void dispose() {
    if (kIsWeb) {
      detachDrag();
      clickGuard.clear();
      web.document.removeEventListener('reset', reset, true.toJS);
    }
    super.dispose();
  }

  void focus(int? i) {
    if (i != null) inputAt(i)?.focus();
  }

  void finishKey() {
    if (keyThumb case final i? when !c.matches(keyStart!)) {
      final owner = c;
      owner.commit(i, SliderReason.stepKey);
      formEvent(owner, NumberFormEvent.change);
    }
    keyStart = null;
    keyThumb = null;
  }

  void pointerEvent(web.PointerEvent e) {
    final el = e.currentTarget as web.HTMLElement;
    double target() =>
        c.valueForFraction(travel.fractionAt(e.viewportX, e.viewportY));
    if (e.type == 'pointerdown') {
      if (!interactive || pointer != null || e.button != 0) return;
      e.preventDefault();
      if (e.isTrusted) {
        el.setPointerCapture(e.pointerId);
        captureTarget = el;
      }
      pointer = e.pointerId;
      final thumb = (e.target as web.Element?)?.closest(
        '[data-slot="slider-thumb"]',
      );
      final track = el.querySelector('[data-slot="slider-track"]') ?? el;
      final trackBox = track.getBoundingClientRect();
      final box = (component.vertical ? trackBox.height : trackBox.width) > 0
          ? trackBox
          : el.getBoundingClientRect();
      final measuredThumb =
          component.thumbAlignment == SliderThumbAlignment.edge
          ? (thumb ?? el.querySelector('[data-slot="slider-thumb"]'))
                ?.getBoundingClientRect()
          : null;
      travel = SliderTravel(
        start: component.vertical ? box.top : box.left,
        extent: component.vertical ? box.height : box.width,
        vertical: component.vertical,
        rtl: web.window.getComputedStyle(el).direction == 'rtl',
        thumbExtent:
            (component.vertical
                ? measuredThumb?.height
                : measuredThumb?.width) ??
            0,
      );
      final index = int.tryParse(thumb?.getAttribute('data-thumb') ?? '');
      final owner = c;
      drag = SliderDrag(
        owner,
        target(),
        onFormEvent: (event) => formEvent(owner, event),
        thumb: index != null && index >= 0 && index < c.length ? index : null,
      );
      setState(() {});
      focus(drag!.focusedIndex);
    } else if (pointer == e.pointerId) {
      if (e.type == 'pointermove' && interactive) {
        final old = drag?.index;
        drag?.update(target());
        if (old != drag?.index) {
          setState(() {});
          focus(drag?.index);
        }
      } else {
        final session = detachDrag();
        setState(() {});
        session?.finish();
      }
    }
  }

  Map<String, String> slotState({int? thumb}) => {
    'data-orientation': component.vertical ? 'vertical' : 'horizontal',
    if (component.disabled || fieldsetDisabled) 'data-disabled': '',
    if (component.readOnly) 'data-readonly': '',
    if (component.required) 'data-required': '',
    if (drag != null && (thumb == null || thumb == drag!.focusedIndex))
      'data-dragging': '',
  };

  Component thumb(int i) {
    final (lo, hi) = c.bounds(i);
    final v = c.valueAt(i);
    final percent = c.fraction(i) * 100;
    final edge = component.thumbAlignment == SliderThumbAlignment.edge;
    final layer = drag?.focusedIndex == i
        ? ';z-index:2'
        : c.lastChangedThumb == i
        ? ';z-index:1'
        : '';
    final placement = component.vertical
        ? 'bottom:$percent%;left:50%;translate:-50% ${edge ? percent : 50}%'
        : edge
        ? 'inset-inline-start:$percent%;top:50%;translate:calc($percent% * var(--slider-thumb-sign,-1)) -50%'
        : 'inset-inline:calc($percent% - 50%) calc(50% - $percent%);margin-inline:auto;justify-self:center;top:50%;translate:0 -50%';
    return div(
      attributes: {
        'data-slot': 'slider-thumb',
        'data-thumb': '$i',
        'data-index': '$i',
        ...slotState(thumb: i),
        'style':
            'position:absolute;$placement;--slider-thumb-position:$percent%$layer',
      },
      [
        input(
          id: thumbId(i),
          type: InputType.range,
          value: '$v',
          disabled: component.disabled,
          attributes: {
            'data-slot': 'slider-thumb-input',
            if (component.disabled || fieldsetDisabled) 'data-disabled': '',
            if (component.readOnly) 'data-readonly': '',
            'style': 'position:absolute;inset:0;width:100%;height:100%;opacity:0;margin:0;pointer-events:none',
            'aria-label': component.thumbLabel(i),
            'min': '$lo',
            'max': '$hi',
            'step': '${c.step}',
            'aria-valuetext': format(v),
            'aria-orientation': component.vertical ? 'vertical' : 'horizontal',
            if (component.form case final form?) 'form': form,
            if (component.readOnly) 'aria-readonly': 'true',
          },
          events: {
            'input': (event) {
              final el = event.currentTarget as web.HTMLInputElement;
              final before = c.values;
              if (interactive && el.valueAsNumber.isFinite) {
                c.move(i, el.valueAsNumber, SliderReason.accessibilityAdjust);
                if (!c.matches(before))
                  c.commit(i, SliderReason.accessibilityAdjust);
              }
              el.value = c.valueAt(i).toString();
            },
            'keydown': (e) {
              final event = e as web.KeyboardEvent;
              if (isComposingKey(event)) return;
              if (event.key == 'Escape' && interactive && drag != null) {
                event.preventDefault();
                event.stopPropagation();
                final id = pointer!, session = detachDrag()!;
                setState(() {});
                clickGuard.arm(pointer: id, untilRelease: true);
                session.cancel();
                syncInputs();
                return;
              }
              final key = const {
                'ArrowLeft': SliderKey.left,
                'ArrowRight': SliderKey.right,
                'ArrowUp': SliderKey.up,
                'ArrowDown': SliderKey.down,
                'Home': SliderKey.home,
                'End': SliderKey.end,
                'PageUp': SliderKey.pageUp,
                'PageDown': SliderKey.pageDown,
              }[event.key];
              if (key == null) return;
              event.preventDefault();
              if (!interactive) return;
              keyStart ??= c.values;
              final owner = c;
              if (owner.key(
                i,
                key,
                shift: event.shiftKey,
                vertical: component.vertical,
                rtl:
                    web.window
                        .getComputedStyle(event.currentTarget as web.Element)
                        .direction ==
                    'rtl',
              )) {
                keyThumb = i;
                formEvent(owner, NumberFormEvent.input);
              }
            },
            'keyup': (_) => finishKey(),
            'blur': (_) => finishKey(),
          },
        ),
      ],
    );
  }

  String get indicatorStyle {
    final start = c.length == 1 ? 0.0 : c.fraction(0) * 100;
    final size = c.fraction(c.length - 1) * 100 - start;
    final placement = component.vertical
        ? 'bottom:$start%;height:$size%;left:0;right:0'
        : 'inset-inline-start:$start%;width:$size%;top:0;bottom:0';
    return 'position:absolute;$placement;--slider-indicator-start:$start%;--slider-indicator-size:$size%';
  }

  @override
  Component build(BuildContext context) => ControllerView<List<double>>(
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
      locked: () => !(kIsWeb ? interactive : editable),
      label: component.thumbLabel(0),
    ),
    builder: () => div(
      key: rootKey,
      id: component.id,
      attributes: {
        'data-slider': '',
        if (component._rtl case final rtl?) 'dir': rtl ? 'rtl' : 'ltr',
        'data-slot': 'slider-root',
        if (c.values.length > 1) 'role': 'group',
        ...slotState(),
        'style': 'position:relative;touch-action:none;',
      },
      events: {
        for (final type in [
          'pointerdown',
          'pointermove',
          'pointerup',
          'pointercancel',
          'lostpointercapture',
        ])
          type: (e) => pointerEvent(e as web.PointerEvent),
      },
      [
        div(
          attributes: {
            'data-slot': 'slider-control',
            ...slotState(),
            'style': 'position:relative;height:100%',
          },
          [
            div(
              attributes: {
                'data-slot': 'slider-track',
                'style': 'position:relative',
                ...slotState(),
              },
              [
                div(
                  attributes: {
                    'data-slot': 'slider-indicator',
                    ...slotState(),
                    'style': indicatorStyle,
                  },
                  [],
                ),
              ],
            ),
            for (var i = 0; i < c.length; i++) thumb(i),
          ],
        ),
        if (component.showValue)
          Component.element(
            tag: 'output',
            attributes: {
              'data-slot': 'slider-value',
              ...slotState(),
              'aria-live': 'off',
              'for': [for (var i = 0; i < c.length; i++) thumbId(i)].join(' '),
            },
            children: [Component.text(c.values.map(format).join(' – '))],
          ),
        input(
          key: formInput,
          type: InputType.hidden,
          name: component.name,
          value: c.formValue,
          disabled: component.disabled,
          attributes: {if (component.form case final form?) 'form': form},
        ),
      ],
    ),
  );
}
