// Jaspr's HTML elements are lowercase classes (label, form, option, a, b,
// i, p, s...), so short parameter names here shadow them on purpose.
// ignore_for_file: avoid_types_as_parameter_names
import 'client_render.dart';
import 'choice_indicator.dart';
import 'dom_observation.dart'
    show
        nativeAccessibleName,
        observationRootName,
        nativeObservationSections,
        observationSecret,
        observationItemDisabled;
import 'dom_tree.dart' show composedClosest;
import 'fieldset_state.dart';
import 'primitive.dart';

import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

abstract class _Check<T> extends StatefulComponent {
  const _Check({
    super.key,
    required this.child,
    this.supplied,
    this.initial,
    this.onChanged,
    this.controller,
    this.disabled,
    this.readOnly = false,
    this.required = false,
    this.id,
    this.name,
    this.form,
    this.formValue = 'on',
    this.controls,
    this.secret = false,
  });
  final T? supplied, initial;
  final CheckController<T>? controller;
  final void Function(T)? onChanged;
  final bool? disabled;
  final bool readOnly, required, secret;
  final String? id, name, form, controls;
  final String formValue;
  final Component child;
  T get fallback;
  T next(T value);
  bool isChecked(T value);
  bool mixed(T value) => false;
  Component? visual(T value);
  String get role;
  @override
  State<_Check<T>> createState() => _CheckState<T>();
}

class SdkCheckbox extends _Check<CheckState> {
  const SdkCheckbox({
    super.key,
    CheckState? value,
    CheckState? defaultValue,
    super.onChanged,
    required super.child,
    this.indicatorBuilder,
    this.keepIndicatorMounted = false,
    CheckboxController? controller,
    super.disabled,
    super.readOnly,
    super.required,
    super.id,
    super.name,
    super.form,
    super.formValue,
    super.controls,
    super.secret,
  }) : super(supplied: value, initial: defaultValue, controller: controller);
  final Component Function(CheckState)? indicatorBuilder;
  final bool keepIndicatorMounted;
  @override
  Component? visual(CheckState value) =>
      value != CheckState.unchecked || keepIndicatorMounted
      ? indicatorBuilder?.call(value)
      : null;
  CheckState get value => supplied ?? controller?.value ?? initial ?? fallback;
  @override
  CheckState get fallback => CheckState.unchecked;
  @override
  CheckState next(CheckState value) => toggleCheck(value);
  @override
  bool isChecked(CheckState value) => value == CheckState.checked;
  @override
  bool mixed(CheckState value) => value == CheckState.mixed;
  @override
  String get role => 'checkbox';
}

class SdkSwitch extends _Check<bool> {
  const SdkSwitch({
    super.key,
    bool? checked,
    bool? defaultChecked,
    super.onChanged,
    required super.child,
    this.thumbBuilder,
    SwitchController? controller,
    super.disabled,
    super.readOnly,
    super.required,
    super.id,
    super.name,
    super.form,
    super.formValue,
  }) : super(
         supplied: checked,
         initial: defaultChecked,
         controller: controller,
       );
  final Component Function(bool)? thumbBuilder;
  @override
  Component? visual(bool value) => thumbBuilder?.call(value);
  bool get checked => supplied ?? controller?.value ?? initial ?? fallback;
  @override
  bool get fallback => false;
  @override
  bool next(bool value) => !value;
  @override
  bool isChecked(bool value) => value;
  @override
  String get role => 'switch';
}

class _CheckState<T> extends State<_Check<T>> {
  final observation = ValueObservationBinding<Object?>();

  late CheckController<T> model;
  final root = GlobalNodeKey<web.HTMLButtonElement>(),
      proxy = GlobalNodeKey<web.HTMLInputElement>();
  bool get disabled =>
      component.disabled ??
      (component.controller?.disabled ??
          (component.supplied != null && component.onChanged == null));
  bool get readOnly => component.readOnly || model.readOnly;
  int request = 0;
  late final reset = ((web.Event e) {
    if (e.target != proxy.currentNode?.form) return;
    scheduleMicrotask(() {
      if (!mounted) return;
      if (!e.defaultPrevented &&
          !(component.supplied != null && component.initial == null)) {
        model.reset();
      }
      native();
    });
  }).toJS;
  void native() {
    if (!mounted || !kIsWeb) return;
    final el = proxy.currentNode;
    if (el == null) return;
    el.checked = component.isChecked(model.value);
    el.indeterminate = component.mixed(model.value);
  }

  web.MutationObserver? fields;
  void bindFieldsets() {
    if (!mounted || !kIsWeb) return;
    fields?.disconnect();
    final el = proxy.currentNode;
    if (el == null) return;
    void check() {
      if (mounted) model.formDisabled(el.matches(':disabled'));
    }

    fields = web.MutationObserver(
      (() {
        check();
      }).toJS,
    );
    for (
      var parent = el.parentElement;
      parent != null;
      parent = parent.parentElement
    ) {
      if (parent.tagName == 'FIELDSET') {
        fields!.observe(
          parent,
          web.MutationObserverInit(
            attributes: true,
            attributeFilter: ['disabled'.toJS].toJS,
          ),
        );
      }
    }
    check();
    native();
  }

  void listen() {
    model =
        component.controller ??
        CheckController<T>(
          initial:
              component.supplied ?? component.initial ?? component.fallback,
          next: component.next,
          controlled: component.supplied != null,
          onChange: (e) => component.onChanged?.call(e.value),
        );
    if (component.initial case final initial?) model.setDefault(initial);
    request = model.focusRequest;
    if (rendersOnClient(context)) model.addListener(update);
  }

  void update() {
    if (!mounted) return;
    setState(() {});
    if (kIsWeb) {
      native();
      if (request != model.focusRequest) {
        request = model.focusRequest;
        root.currentNode?.focus();
      }
    }
  }

  @override
  void initState() {
    super.initState();
    listen();
    if (kIsWeb) {
      web.document.addEventListener('reset', reset, true.toJS);
      context.binding.addPostFrameCallback(bindFieldsets);
    }
  }

  @override
  void didUpdateComponent(_Check<T> old) {
    super.didUpdateComponent(old);
    if (old.controller != component.controller ||
        (old.supplied == null) != (component.supplied == null)) {
      model.removeListener(update);
      model.formDisabled(false);
      listen();
    } else if (component.controller == null) {
      model.removeListener(update);
      if (component.supplied case final value?) model.sync(value);
      if (component.initial case final initial?) model.setDefault(initial);
      if (rendersOnClient(context)) model.addListener(update);
    }
    if (kIsWeb) context.binding.addPostFrameCallback(bindFieldsets);
  }

  @override
  void dispose() {
    observation.dispose();
    model.removeListener(update);
    fields?.disconnect();
    model.formDisabled(false);
    if (kIsWeb) web.document.removeEventListener('reset', reset, true.toJS);
    super.dispose();
  }

  void toggle() {
    if (disabled ||
        readOnly ||
        root.currentNode?.matches(':disabled') == true) {
      return;
    }
    if (model.toggle()) {
      native();
      final el = proxy.currentNode;
      for (final name in ['input', 'change']) {
        el?.dispatchEvent(web.Event(name, web.EventInit(bubbles: true)));
      }
    }
  }

  @override
  Component build(BuildContext context) {
    model.bindObservation(
      observation,
      SdkObservationScope.of(
        context,
        placement: observation,
        anchor: () => root.currentNode,
      ),
      component: component.role,
      rendererLocked: () => disabled || readOnly,
      resolveSecret: () =>
          component.secret || observationSecret(root.currentNode),
      resolveLabel: () {
        final node = root.currentNode;
        if (component.secret || observationSecret(node)) return null;
        if (node == null) return component.id;
        if (composedClosest(node, '[data-agent-hidden]') != null) return null;
        return component.id ?? nativeAccessibleName(node);
      },
      resolveSections: () => nativeObservationSections(root.currentNode),
    );

    final w = component,
        value = model.value,
        on = w.isChecked(value),
        mixed = w.mixed(value),
        required = w.required || model.required;
    final visual = w.visual(value);
    return Component.fragment([
      button(
        key: root,
        id: w.id,
        type: ButtonType.button,
        disabled: disabled,
        attributes: {
          'role': w.role,
          'data-slot': w.role,
          if (w.secret) 'data-agent-secret': '',
          'aria-checked': mixed ? 'mixed' : on.toString(),
          if (readOnly) 'aria-readonly': 'true',
          if (required) 'aria-required': 'true',
          if (disabled) 'data-disabled': '',
          if (on) 'data-checked': '',
          if (mixed) 'data-indeterminate': '',
          if (w.controls != null) 'aria-controls': w.controls!,
        },
        onClick: toggle,
        [
          ChoiceIndicator(
            slot: w.role == 'switch' ? 'switch-thumb' : 'checkbox-indicator',
            checked: on,
            mixed: mixed,
            child: visual,
          ),
          w.child,
        ],
      ),
      input(
        key: proxy,
        type: InputType.checkbox,
        name: w.name,
        value: w.formValue,
        checked: on,
        disabled: disabled,
        attributes: {
          'tabindex': '-1',
          'aria-hidden': 'true',
          'data-slot': '${w.role}-input',
          'style': 'position:absolute;width:1px;height:1px;opacity:0;pointer-events:none;clip-path:inset(50%)',
          if (required) 'required': '',
          if (w.form != null) 'form': w.form!,
        },
        events: {
          'invalid': (event) {
            event.preventDefault();
            root.currentNode?.focus();
          },
          'click': (event) {
            event.preventDefault();
            toggle();
          },
        },
      ),
    ]);
  }
}

class SdkCheckboxGroup extends StatefulComponent {
  const SdkCheckboxGroup({
    super.key,
    required this.id,
    this.label = '',
    this.labelledBy,
    required this.controller,
    this.name,
    this.form,
    this.parentLabel,
  });
  final String id, label;
  final String? labelledBy;
  final String? name, form, parentLabel;
  final CheckboxGroupController controller;
  @override
  State<SdkCheckboxGroup> createState() => _CheckboxGroup();
}

class _CheckboxGroup extends State<SdkCheckboxGroup>
    with FieldsetState<SdkCheckboxGroup> {
  final root = GlobalNodeKey<web.HTMLElement>();
  @override
  web.HTMLElement? get fieldsetControl => root.currentNode;
  @override
  bool get useLegendName => component.labelledBy == null;
  final observation = ValueObservationBinding<List<String>>();
  CheckboxGroupController get c => component.controller;
  final proxy = GlobalNodeKey<web.HTMLInputElement>();
  bool get hasValue => c.items.any((i) => !i.disabled && c.checked(i.value));
  late final reset = ((web.Event e) {
    if (e.target == proxy.currentNode?.form) {
      scheduleMicrotask(() {
        if (!mounted) return;
        if (!e.defaultPrevented) c.reset();
        native();
      });
    }
  }).toJS;
  void native() {
    if (mounted && kIsWeb) proxy.currentNode?.checked = hasValue;
  }

  void update() {
    setState(() {});
    native();
  }

  @override
  void initState() {
    super.initState();
    if (rendersOnClient(context)) c.addListener(update);
    if (kIsWeb) {
      web.document.addEventListener('reset', reset, true.toJS);
      context.binding.addPostFrameCallback(native);
    }
  }

  @override
  void didUpdateComponent(SdkCheckboxGroup old) {
    super.didUpdateComponent(old);
    if (c != old.controller) {
      old.controller.removeListener(update);
      if (rendersOnClient(context)) c.addListener(update);
    }
    if (kIsWeb) context.binding.addPostFrameCallback(native);
  }

  @override
  void dispose() {
    observation.dispose();
    c.removeListener(update);
    if (kIsWeb) web.document.removeEventListener('reset', reset, true.toJS);
    super.dispose();
  }

  String id(String value) => '${component.id}-${Uri.encodeComponent(value)}';
  void focus() {
    final i = c.items.where((i) => !i.disabled).firstOrNull;
    if (i != null) {
      (web.document.getElementById(id(i.value)) as web.HTMLElement?)?.focus();
    }
  }

  @override
  Component build(BuildContext context) {
    c.bindObservation(
      observation,
      SdkObservationScope.of(context, placement: observation),
      label: component.label,
      resolveLabel: () =>
          observationRootName(root.currentNode, component.label),
      resolveSections: () => nativeObservationSections(root.currentNode),
      inheritedDisabled: () => fieldsetDisabled,
      resolveSecret: () => observationSecret(root.currentNode),
      itemDisabled: (key) => observationItemDisabled(root.currentNode, id(key)),
    );
    final w = component;
    return div(
      key: root,
      id: w.id,
      attributes: {
        'role': 'group',
        if (c.secret) 'data-agent-secret': '',
        ...nameAttributes(
          label: w.label.isEmpty ? null : w.label,
          labelledBy: w.labelledBy,
        ),
        'data-slot': 'checkbox-group',
        if (c.disabled || fieldsetDisabled) 'aria-disabled': 'true',
        if (c.readOnly) 'data-readonly': '',
        if (c.required) 'data-required': '',
      },
      events: {
        'focusin': (_) => refreshLegendName(),
        'click': (e) {
          if (e.target == e.currentTarget) focus();
        },
      },
      [
        if (w.parentLabel case final parent?)
          SdkCheckbox(
            secret: c.secret,
            id: '${w.id}-parent',
            value: c.parentState,
            disabled: c.disabled,
            readOnly: c.readOnly,
            form: w.form,
            controls: c.items.map((i) => id(i.value)).join(' '),
            onChanged: (_) => c.toggleAll(),
            child: .text(parent),
          ),
        for (final i in c.items)
          SdkCheckbox(
            secret: c.secret,
            id: id(i.value),
            value: c.checked(i.value)
                ? CheckState.checked
                : CheckState.unchecked,
            disabled: c.disabled || i.disabled,
            readOnly: c.readOnly,
            form: w.form,
            name: w.name,
            formValue: i.value,
            onChanged: (_) => c.press(i.value),
            child: .text(i.label),
          ),
        input(
          key: proxy,
          type: InputType.checkbox,
          checked: hasValue,
          disabled: c.disabled,
          attributes: {
            'tabindex': '-1',
            'aria-hidden': 'true',
            'data-slot': 'checkbox-group-input',
            'style': 'position:absolute;opacity:0;width:1px;height:1px;pointer-events:none',
            if (w.form != null) 'form': w.form!,
            if (c.required) 'required': '',
          },
          events: {
            'invalid': (e) {
              e.preventDefault();
              focus();
            },
          },
        ),
      ],
    );
  }
}
