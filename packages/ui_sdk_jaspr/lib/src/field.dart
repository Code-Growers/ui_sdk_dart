import 'dart:async';

import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;
import 'package:jaspr/dom.dart' as dom;
import 'package:jaspr/jaspr.dart';

import 'text_input.dart';

import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'announce.dart';
import 'component_validity.dart';
import 'label.dart';
export 'label.dart';

class FieldControl {
  const FieldControl({
    required this.id,
    required this.disabled,
    required this.required,
    required this.attributes,
    required this.reveal,
    required this.update,
    required this.reset,
    this.name,
  });
  final String id;
  final String? name;
  final bool disabled, required;
  final Map<String, String> attributes;
  final void Function(String) reveal, update;
  final void Function() reset;
  SdkInput input(
    InputController controller, {
    bool multiline = false,
    dom.InputType type = dom.InputType.text,
    String? placeholder,
  }) => SdkInput(
    id: id,
    controller: controller,
    name: name,
    disabled: disabled,
    required: required,
    multiline: multiline,
    type: type,
    placeholder: placeholder,
    attributes: attributes,
    onInvalid: reveal,
    onValidityChange: update,
    onReset: reset,
  );
}

/// The field's authored label and validation on a composite control.
class SdkFieldScope extends InheritedComponent {
  const SdkFieldScope({
    required this.controlId,
    required this.attributes,
    required super.child,
  });

  final String controlId;
  final Map<String, String> attributes;

  static SdkFieldScope? of(BuildContext context, String controlId) {
    final field = context
        .dependOnInheritedComponentOfExactType<SdkFieldScope>();
    return field?.controlId == controlId ? field : null;
  }

  @override
  bool updateShouldNotify(SdkFieldScope old) =>
      old.controlId != controlId || old.attributes != attributes;
}

/// Whether [control] is [field]'s own. A field doesn't reach into a popup
/// inside it: a control there is the popup's own, like a search box in a menu
/// or popover beside the field's input.
bool fieldReaches(web.Element field, web.Element control) {
  if (!field.contains(control)) return false;
  final popup = control.parentElement?.closest(
    'dialog,[popover],[role="menu"]',
  );
  return popup == null || !field.contains(popup);
}

class SdkField extends StatefulComponent {
  const SdkField({
    super.key,
    required this.id,
    required this.label,
    required this.builder,
    this.name,
    this.description,
    this.descriptions = const [],
    this.error,
    this.errors = const [],
    this.invalid,
    this.disabled = false,
    this.required = false,
    this.describedBy,
  });
  final String id, label;
  final String? name, description, error, describedBy;
  final List<FieldText> descriptions;
  final List<FieldErrorMessage> errors;
  final bool? invalid;
  final bool disabled, required;
  final Component Function(FieldControl control) builder;
  @override
  State<SdkField> createState() => _FieldState();
}

class _FieldState extends State<SdkField> {
  String message = '';
  bool revealed = false, focused = false;
  Set<FieldValidity> flags = {};
  Set<FieldValidity> validity() {
    if (!kIsWeb) return {};
    final el = web.document.getElementById(component.id);
    final v = switch (el?.tagName) {
      'INPUT' => (el as web.HTMLInputElement).validity,
      'TEXTAREA' => (el as web.HTMLTextAreaElement).validity,
      'SELECT' => (el as web.HTMLSelectElement).validity,
      _ => null,
    };
    return {
      if (v?.valueMissing == true) FieldValidity.valueMissing,
      if (v?.typeMismatch == true) FieldValidity.typeMismatch,
      if (v?.patternMismatch == true) FieldValidity.patternMismatch,
      if (v?.tooLong == true) FieldValidity.tooLong,
      if (v?.tooShort == true) FieldValidity.tooShort,
      if (v?.rangeUnderflow == true) FieldValidity.rangeUnderflow,
      if (v?.rangeOverflow == true) FieldValidity.rangeOverflow,
      if (v?.stepMismatch == true) FieldValidity.stepMismatch,
      if (v?.badInput == true) FieldValidity.badInput,
      if (v?.customError == true) FieldValidity.customError,
    };
  }

  void update(String text) {
    final next = validity();
    if (message != text ||
        flags.length != next.length ||
        !flags.containsAll(next)) {
      setState(() {
        message = text;
        flags = next;
      });
    }
  }

  void reveal(String text) {
    hush();
    setState(() {
      flags = validity();
      revealed = true;
      message = text;
    });
  }

  final root = GlobalNodeKey<web.HTMLElement>();

  // Errors in the first render, or revealed by a submit, aren't announced:
  // the page loading or focus moving to the invalid control reads them.
  bool quiet = true;
  Timer? quietTimer;
  void hush() {
    quiet = true;
    quietTimer?.cancel();
    quietTimer = Timer(Duration.zero, () => quiet = false);
  }

  // Each shown error element and the text last read from it.
  final watched = <String, _ErrorWatch>{};
  void Function()? stopValidity;

  // Screen readers don't read an error that appears or changes while the
  // person stays where they are, so its text goes to the shared announcer.
  void watchErrors(Iterable<String> ids) {
    if (!mounted) return;
    final shown = ids.toSet();
    watched.removeWhere((id, watch) {
      if (shown.contains(id)) return false;
      watch.timer?.cancel();
      return true;
    });
    for (final id in shown) {
      final el = web.document.getElementById(id);
      if (el == null) continue;
      final watch = watched[id] ??= _ErrorWatch(silent: quiet);
      String textOf() =>
          (el.textContent ?? '').replaceAll(RegExp(r'\s+'), ' ').trim();
      void say() {
        final text = textOf();
        if (text.isEmpty || text == watch.said) return;
        watch.said = text;
        if (!watch.silent && el.isConnected) {
          announce(text, document: el.ownerDocument);
        }
      }

      if (watch.timer == null) {
        // A framework may fill the text after the error renders.
        watch.timer = Timer(Duration.zero, () {
          if (watch.silent) watch.said = textOf();
          watch.silent = false;
          say();
        });
      } else {
        say();
      }
    }
  }

  @override
  void initState() {
    super.initState();
    if (kIsWeb) {
      hush();
      // A component's own check, like a date picker's text that isn't a
      // date, changes its control's validity without an event.
      stopValidity = onValidityChange((control) {
        final field = root.currentNode;
        if (!mounted ||
            !(control.id == component.id ||
                field != null && fieldReaches(field, control))) {
          return;
        }
        update(
          control.isA<web.HTMLInputElement>()
              ? (control as web.HTMLInputElement).validationMessage
              : message,
        );
      });
    }
  }

  void setFocused(bool value) {
    if (mounted) setState(() => focused = value);
  }

  @override
  void dispose() {
    stopValidity?.call();
    quietTimer?.cancel();
    for (final watch in watched.values) {
      watch.timer?.cancel();
    }
    super.dispose();
  }

  @override
  Component build(BuildContext context) {
    final f = component,
        id = f.id,
        invalid = f.invalid ?? (revealed && message.isNotEmpty);
    final error = f.error ?? message;
    final errors = f.errors.where(
      (e) => e.shows(
        invalid: invalid,
        disabled: f.disabled,
        external: f.invalid != null,
        flags: flags,
      ),
    );
    final showDefault =
        !f.disabled &&
        invalid &&
        error.isNotEmpty &&
        (f.errors.isEmpty || f.error != null);
    final ids = {
      ...?f.describedBy?.split(RegExp(r'\s+')).where((s) => s.isNotEmpty),
      if (f.description != null) '$id-description',
      ...f.descriptions.map((d) => d.id),
      if (showDefault) '$id-error',
      ...errors.map((e) => e.id),
    }.join(' ');
    if (kIsWeb) {
      final errorIds = [
        if (showDefault) '$id-error',
        ...errors.map((e) => e.id),
      ];
      context.binding.addPostFrameCallback(() => watchErrors(errorIds));
    }
    return dom.div(
      key: root,
      attributes: {
        'data-field': '',
        if (focused) 'data-focused': '',
        if (f.disabled) 'data-disabled': '',
        if (f.required) 'data-required': '',
        if (invalid) 'data-invalid': '',
        if (f.invalid == null && revealed && !invalid) 'data-valid': '',
      },
      events: {
        // Removing a focused control fires focusout during a build.
        'focusin': (_) => scheduleMicrotask(() => setFocused(true)),
        'focusout': (_) => scheduleMicrotask(() => setFocused(false)),
      },
      [
        SdkLabel(
          id: '$id-label',
          controlId: id,
          child: Component.text(f.label),
        ),
        SdkFieldScope(
          controlId: id,
          attributes: {
            if (ids.isNotEmpty) 'aria-describedby': ids,
            if (invalid) 'aria-invalid': 'true',
          },
          child: f.builder(
            FieldControl(
              id: id,
              name: f.name,
              disabled: f.disabled,
              required: f.required,
              attributes: {
                if (ids.isNotEmpty) 'aria-describedby': ids,
                if (invalid) 'aria-invalid': 'true',
              },
              reveal: reveal,
              update: update,
              reset: () => setState(() {
                revealed = false;
                message = '';
              }),
            ),
          ),
        ),
        if (f.description case final text?)
          dom.p(id: '$id-description', [.text(text)]),
        for (final d in f.descriptions) dom.p(id: d.id, [.text(d.text)]),
        if (showDefault) dom.p(id: '$id-error', [.text(error)]),
        for (final e in errors) dom.p(id: e.id, [.text(e.text)]),
      ],
    );
  }
}

class SdkFieldGroup extends StatelessComponent {
  const SdkFieldGroup(this.children, {super.key});
  final List<Component> children;
  @override
  Component build(BuildContext context) =>
      dom.div(attributes: {'data-slot': 'field-group'}, children);
}

class SdkFieldSet extends StatelessComponent {
  const SdkFieldSet({
    super.key,
    required this.id,
    required this.legend,
    this.legends = const [],
    required this.children,
    this.description,
    this.descriptions = const [],
    this.disabled = false,
  });
  final String id, legend;
  final List<FieldText> legends, descriptions;
  final String? description;
  final bool disabled;
  final List<Component> children;
  @override
  Component build(BuildContext context) => dom.fieldset(
    id: id,
    disabled: disabled,
    attributes: {
      'data-slot': 'field-set',
      'aria-labelledby': ['$id-legend', ...legends.map((e) => e.id)].join(' '),
      if (description != null || descriptions.isNotEmpty)
        'aria-describedby': [
          if (description != null) '$id-description',
          ...descriptions.map((e) => e.id),
        ].join(' '),
      if (disabled) 'data-disabled': '',
    },
    [
      dom.legend(id: '$id-legend', [Component.text(legend)]),
      for (final legend in legends)
        dom.legend(id: legend.id, [Component.text(legend.text)]),
      for (final d in descriptions) dom.p(id: d.id, [Component.text(d.text)]),
      if (description case final value?)
        dom.p(id: '$id-description', [Component.text(value)]),
      ...children,
    ],
  );
}

class _ErrorWatch {
  _ErrorWatch({required this.silent});
  bool silent;
  String said = '';
  Timer? timer;
}
