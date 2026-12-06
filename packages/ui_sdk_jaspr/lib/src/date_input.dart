// Jaspr's HTML elements are lowercase classes (label, form, option, a, b,
// i, p, s...), so short parameter names here shadow them on purpose.
// ignore_for_file: avoid_types_as_parameter_names
import 'input_event.dart' show isKeyEvent;
import 'client_render.dart';
import 'component_validity.dart';
import 'segment_submit.dart';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:universal_web/web.dart' as web;
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'controller_view.dart';

import 'dart:async';

import 'package:universal_web/js_interop.dart';

class SdkDateInput extends StatelessComponent {
  const SdkDateInput({
    super.key,
    required this.id,
    required this.label,
    required this.controller,
    this.observe = true,
    this.name,
    this.form,
    this.partLabel,
    this.invalidMessage = "Enter a valid value.",
  });
  final String id, label, invalidMessage;
  final String? name, form;

  /// Registers the field for agent observation. A typed primitive that hosts
  /// the field observes it instead.
  final bool observe;
  final DateInputController controller;
  final String Function(DatePart)? partLabel;
  String get slot => controller.timeOnly ? 'time-input' : 'date-input';

  Component segment(DatePart part, int index) {
    final c = controller;
    final (lo, hi) = c.bounds(part);
    void focus(int i) {
      if (i < 0 || i >= c.parts.length) return;
      (web.document.getElementById(
        '$id-${c.parts[i].name}',
      ) as web.HTMLInputElement?)?.focus();
    }

    return input(
      type: InputType.text,
      id: '$id-${part.name}',
      value: c.text(part),
      disabled: c.disabled,
      attributes: {
        'role': 'spinbutton',
        'data-slot': '$slot-segment',
        'data-type': part.name,
        if (form != null) 'form': form!,
        'aria-label': partLabel?.call(part) ?? part.name,
        'inputmode': part == DatePart.dayPeriod ? 'text' : 'numeric',
        if (part == DatePart.dayPeriod && c.number(part) != null)
          'aria-valuetext': c.text(part),
        'aria-valuemin': '$lo',
        'aria-valuemax': '$hi',
        if (c.number(part) case final n?) 'aria-valuenow': '$n',
        'size': '${c.width(part)}',
        'maxlength': '${c.width(part)}',
        'placeholder': part == DatePart.year ? 'YYYY' : '––',
        if (c.readOnly) 'readonly': '',
        if (c.required) 'aria-required': 'true',
        if (c.invalid) 'aria-invalid': 'true',
      },
      events: {
        'focus': (e) => (e.currentTarget as web.HTMLInputElement).select(),
        // Leaving a segment settles a digit still waiting for the next.
        'blur': (_) => c.finish(),
        'input': (e) {
          final el = e.currentTarget as web.HTMLInputElement;
          final digits = el.value;
          if (c.separatorTyped(part, digits)) {
            el.value = c.text(part);
            focus(index + 1);
            return;
          }
          final accepted = c.edit(part, digits);
          el.value = c.text(part);
          if (accepted && digits.length == c.width(part)) focus(index + 1);
        },
        'paste': (e) {
          final text = (e as web.ClipboardEvent).clipboardData?.getData(
            'text/plain',
          );
          if (text != null &&
              !c.disabled &&
              !c.readOnly &&
              c.setValue(text.trim(), reason: DateInputReason.paste)) {
            e.preventDefault();
          }
        },
        'keydown': (e) {
          // A keydown with no key, like the one autofill sends, isn't a key.
          if (!isKeyEvent(e)) return;
          final k = e as web.KeyboardEvent;
          if (k.isComposing || k.altKey || k.ctrlKey || k.metaKey) return;
          final el = k.currentTarget as web.HTMLInputElement;
          switch (k.key) {
            case 'Enter':
              // The form submits right after Enter, so the waiting digit
              // makes the value first.
              c.finish();
            case 'ArrowUp':
            case 'ArrowDown':
            case 'Home':
            case 'End':
              k.preventDefault();
              c.step(
                part,
                k.key == 'ArrowDown' || k.key == 'Home' ? -1 : 1,
                boundary: k.key == 'Home' || k.key == 'End',
              );
            case 'ArrowLeft':
            case 'ArrowRight':
              k.preventDefault();
              final rtl = web.window.getComputedStyle(el).direction == 'rtl';
              focus(index + ((k.key == 'ArrowRight') != rtl ? 1 : -1));
            case 'Backspace':
            case 'Delete':
              // WebKit sends no beforeinput when a segment has nothing left
              // to delete, so the key alone empties it, then moves back.
              k.preventDefault();
              if (c.disabled || c.readOnly) return;
              if (c.text(part).isNotEmpty) {
                c.edit(part, '');
                el.value = c.text(part);
              } else if (k.key == 'Backspace') {
                focus(index - 1);
              }
          }
        },
      },
    );
  }

  @override
  Component build(BuildContext context) => ControllerView<String?>(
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
    builder: () => div(
      id: id,
      attributes: {'role': 'group', 'aria-label': label, 'data-slot': slot},
      [
        for (var i = 0; i < controller.parts.length; i++) ...[
          segment(controller.parts[i], i),
          if (i + 1 < controller.parts.length)
            span(
              attributes: {
                'aria-hidden': 'true',
                'data-slot': '$slot-segment',
                'data-type': 'literal',
              },
              [.text(controller.separatorAfter(i))],
            ),
        ],
        _DateFormInput(owner: this),
      ],
    ),
  );
}

class _DateFormInput extends StatefulComponent {
  const _DateFormInput({required this.owner});
  final SdkDateInput owner;
  @override
  State<_DateFormInput> createState() => _DateFormState();
}

class _DateFormState extends State<_DateFormInput> {
  final node = GlobalNodeKey<web.HTMLInputElement>();
  SdkDateInput get w => component.owner;
  void sync() {
    final el = node.currentNode;
    if (el == null) return;
    el.value = w.controller.value ?? '';
    setComponentValidity(
      el,
      w.controller.invalid && !w.controller.readOnly ? w.invalidMessage : '',
    );
  }

  // Each segment, and the hidden input, counts as a segment for Enter.
  final _segmentBindings = <(web.HTMLInputElement, void Function())>[];
  void bindSegments() {
    if (!mounted) return;
    final found = web.document.getElementById(w.id)?.querySelectorAll('input');
    final inputs = <web.HTMLInputElement>[
      for (var i = 0; i < (found?.length ?? 0); i++)
        if (found!.item(i) case final el? when el.isA<web.HTMLInputElement>())
          el as web.HTMLInputElement,
    ];
    _segmentBindings.removeWhere((binding) {
      if (inputs.contains(binding.$1)) return false;
      binding.$2();
      return true;
    });
    for (final el in inputs) {
      if (_segmentBindings.every((binding) => binding.$1 != el)) {
        _segmentBindings.add((el, bindSegmentSubmit(el)));
      }
    }
  }

  void unbindSegments() {
    for (final binding in _segmentBindings) {
      binding.$2();
    }
    _segmentBindings.clear();
  }

  late final reset = ((web.Event event) {
    if (event.target != node.currentNode?.form) return;
    scheduleMicrotask(() {
      if (!mounted || event.defaultPrevented) return;
      w.controller.reset();
      sync();
    });
  }).toJS;
  @override
  void initState() {
    super.initState();
    if (kIsWeb) {
      if (rendersOnClient(context)) w.controller.addListener(sync);
      web.document.addEventListener('reset', reset, true.toJS);
      context.binding.addPostFrameCallback(sync);
      context.binding.addPostFrameCallback(bindSegments);
    }
  }

  @override
  void didUpdateComponent(_DateFormInput old) {
    super.didUpdateComponent(old);
    if (!kIsWeb) return;
    if (w.controller != old.owner.controller) {
      old.owner.controller.removeListener(sync);
      if (rendersOnClient(context)) w.controller.addListener(sync);
    }
    sync();
    context.binding.addPostFrameCallback(bindSegments);
  }

  @override
  void dispose() {
    if (kIsWeb) {
      w.controller.removeListener(sync);
      web.document.removeEventListener('reset', reset, true.toJS);
      unbindSegments();
    }
    super.dispose();
  }

  @override
  Component build(BuildContext context) => input(
    key: node,
    type: InputType.text,
    name: w.name,
    value: w.controller.value ?? '',
    disabled: w.controller.disabled,
    attributes: {
      'aria-hidden': 'true',
      'tabindex': '-1',
      'data-slot': 'date-input-form-input',
      'style': 'position:absolute;width:1px;height:1px;clip-path:inset(50%)',
      if (w.form != null) 'form': w.form!,
      if (w.controller.required) 'required': '',
      if (w.controller.readOnly) 'readonly': '',
    },
    events: {
      'invalid': (e) {
        e.preventDefault();
        (web.document.getElementById(
          '${w.id}-${w.controller.parts.first.name}',
        ) as web.HTMLElement?)?.focus();
      },
    },
  );
}

class SdkTimeInput extends SdkDateInput {
  const SdkTimeInput({
    super.key,
    required TimeInputController controller,
    super.observe,
    required super.label,
    required super.id,
    super.name,
    super.form,
    super.partLabel,
    super.invalidMessage,
  }) : super(controller: controller);
}
