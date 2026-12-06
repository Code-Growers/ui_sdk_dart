import 'controller_form_field.dart';
import 'field.dart' show SdkFieldSet;
import 'primitive.dart';

import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'control.dart';

abstract class _Check<T> extends StatefulWidget {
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
    this.requiredMessage = 'Select this option.',
    this.onSaved,
    this.secret = false,
  });
  final T? supplied, initial;
  final CheckController<T>? controller;
  final ValueChanged<T>? onChanged;
  final bool? disabled;
  final bool readOnly, required, secret;
  final String requiredMessage;
  final FormFieldSetter<T>? onSaved;
  final Widget child;
  T get fallback;
  T next(T value);
  bool isChecked(T value);
  bool mixed(T value) => false;
  Widget? visual(T value);
  bool get isSwitch;
  @override
  State<_Check<T>> createState() => _CheckState<T>();
}

/// A checkbox that can be checked, unchecked or indeterminate, alone or in an
/// [SdkCheckboxGroup].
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
    super.requiredMessage,
    super.onSaved,
    super.secret,
  }) : super(supplied: value, initial: defaultValue, controller: controller);
  final Widget Function(CheckState)? indicatorBuilder;
  final bool keepIndicatorMounted;
  @override
  Widget? visual(CheckState value) =>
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
  bool get isSwitch => false;
}

/// An on and off switch.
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
    super.requiredMessage,
    super.onSaved,
  }) : super(
         supplied: checked,
         initial: defaultChecked,
         controller: controller,
       );
  final Widget Function(bool)? thumbBuilder;
  @override
  Widget? visual(bool value) => thumbBuilder?.call(value);
  bool get checked => supplied ?? controller?.value ?? initial ?? fallback;
  @override
  bool get fallback => false;
  @override
  bool next(bool value) => !value;
  @override
  bool isChecked(bool value) => value;
  @override
  bool get isSwitch => true;
}

class _CheckState<T> extends State<_Check<T>> {
  final observation = ValueObservationBinding<Object?>();

  late CheckController<T> model;
  final focus = FocusNode();
  final field = GlobalKey<FormFieldState<T>>();
  int request = 0;
  bool resetting = false;
  bool inheritedDisabled = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    inheritedDisabled = SdkFieldSet.disabledOf(context);
  }

  bool get disabled =>
      inheritedDisabled ||
      (widget.disabled ??
          widget.controller?.disabled ??
          (widget.supplied != null && widget.onChanged == null));
  bool get readOnly => widget.readOnly || model.readOnly;
  void listen() {
    model =
        widget.controller ??
        CheckController<T>(
          initial: widget.supplied ?? widget.initial ?? widget.fallback,
          controlled: widget.supplied != null,
          onChange: (e) => widget.onChanged?.call(e.value),
          next: widget.next,
        );
    if (widget.initial case final initial?) model.setDefault(initial);
    request = model.focusRequest;
    model.addListener(update);
  }

  void update() {
    if (!mounted) return;
    if (request != model.focusRequest) {
      request = model.focusRequest;
      if (!disabled) focus.requestFocus();
    }
    if (!resetting && model.value != field.currentState?.value) {
      field.currentState?.didChange(model.value);
    }
    setState(() {});
  }

  @override
  void initState() {
    super.initState();
    listen();
  }

  @override
  void didUpdateWidget(_Check<T> old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller ||
        (old.supplied == null) != (widget.supplied == null)) {
      model.removeListener(update);
      listen();
    } else if (widget.controller == null) {
      model.removeListener(update);
      if (widget.supplied case final value?) model.sync(value);
      if (widget.initial case final initial?) model.setDefault(initial);
      model.addListener(update);
    }
  }

  @override
  void dispose() {
    observation.dispose();
    model.removeListener(update);
    focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    model.bindObservation(
      observation,
      SdkObservationScope.of(context, placement: observation),
      component: widget.isSwitch ? 'switch' : 'checkbox',
      rendererLocked: () => disabled || readOnly,
      resolveSecret: () => widget.secret,
      resolveLabel: () => !widget.secret && widget.child is Text
          ? (widget.child as Text).data
          : null,
    );

    final w = widget, checked = w.isChecked(model.value);
    final visual = w.visual(model.value);
    return ControllerFormField<T>(
      key: field,
      readValue: () => model.value,
      enabled: !disabled,
      onSaved: (_) => w.onSaved?.call(model.value),
      validator: (_) => !disabled && (w.required || model.required) && !checked
          ? w.requiredMessage
          : null,
      resetController: () {
        resetting = true;
        try {
          if (!(w.supplied != null && w.initial == null)) model.reset();
        } finally {
          resetting = false;
        }
      },
      builder: (state) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SdkActionControl(
            focusNode: focus,
            checked: w.isSwitch ? null : checked,
            mixed: w.isSwitch ? null : w.mixed(model.value),
            toggled: w.isSwitch ? checked : null,
            activate: disabled
                ? null
                : () {
                    if (!readOnly) model.toggle();
                  },
            child: visual == null
                ? w.child
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ExcludeSemantics(child: visual),
                      w.child,
                    ],
                  ),
          ),
          if (state.errorText case final error?)
            Semantics(liveRegion: true, child: Text(error)),
        ],
      ),
    );
  }
}

/// A set of checkboxes that share one list of checked values, optionally with a
/// parent checkbox.
class SdkCheckboxGroup extends StatefulWidget {
  const SdkCheckboxGroup({
    super.key,
    this.label = '',
    this.onSaved,
    required this.controller,
    this.parentLabel,
    this.requiredMessage = 'Choose at least one option.',
  });
  final String label, requiredMessage;
  final FormFieldSetter<List<String>>? onSaved;
  final String? parentLabel;
  final CheckboxGroupController controller;
  @override
  State<SdkCheckboxGroup> createState() => _Group();
}

class _Group extends State<SdkCheckboxGroup> {
  final observation = ValueObservationBinding<List<String>>();
  CheckboxGroupController get c => widget.controller;
  final field = GlobalKey<FormFieldState<List<String>>>();
  bool resetting = false;
  void update() {
    if (!resetting) field.currentState?.didChange(c.value);
    setState(() {});
  }

  @override
  void initState() {
    super.initState();
    c.addListener(update);
  }

  @override
  void didUpdateWidget(SdkCheckboxGroup old) {
    super.didUpdateWidget(old);
    if (old.controller != c) {
      old.controller.removeListener(update);
      c.addListener(update);
    }
  }

  @override
  void dispose() {
    observation.dispose();
    c.removeListener(update);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disabled = c.disabled || SdkFieldSet.disabledOf(context);
    final label = widget.label.isEmpty
        ? SdkFieldSet.legendOf(context)
        : widget.label;
    c.bindObservation(
      observation,
      SdkObservationScope.of(context, placement: observation),
      label: widget.label,
      resolveLabel: () => label,
      inheritedDisabled: () => disabled,
    );
    return ControllerFormField<List<String>>(
      key: field,
      readValue: () => c.value,
      enabled: !disabled,
      onSaved: (_) => widget.onSaved?.call(c.value),
      validator: (_) =>
          !disabled &&
              c.required &&
              !c.items.any((i) => !i.disabled && c.checked(i.value))
          ? widget.requiredMessage
          : null,
      resetController: () {
        resetting = true;
        try {
          c.reset();
        } finally {
          resetting = false;
        }
      },
      builder: (state) => Semantics(
        container: true,
        explicitChildNodes: true,
        label: label,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.parentLabel case final label?)
              SdkCheckbox(
                secret: c.secret,
                value: c.parentState,
                disabled: c.disabled,
                readOnly: c.readOnly,
                onChanged: (_) => c.toggleAll(),
                child: Text(label),
              ),
            for (final i in c.items)
              SdkCheckbox(
                secret: c.secret,
                key: ValueKey(i.value),
                value: c.checked(i.value)
                    ? CheckState.checked
                    : CheckState.unchecked,
                disabled: c.disabled || i.disabled,
                readOnly: c.readOnly,
                onChanged: (_) => c.press(i.value),
                child: Text(i.label),
              ),
            if (state.errorText case final text?)
              Semantics(liveRegion: true, child: Text(text)),
          ],
        ),
      ),
    );
  }
}
