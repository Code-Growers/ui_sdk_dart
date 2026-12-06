import 'controller_form_field.dart';

import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'text_input.dart';

/// A label that names a control and focuses it when pressed.
class SdkLabel extends StatelessWidget {
  const SdkLabel({
    super.key,
    required this.focusNode,
    required this.child,
    this.disabled = false,
    this.onActivate,
  });
  final bool disabled;
  final VoidCallback? onActivate;
  final FocusNode focusNode;
  final Widget child;
  @override
  Widget build(BuildContext context) => GestureDetector(
    excludeFromSemantics: true,
    onTap: disabled
        ? null
        : () {
            if (focusNode.canRequestFocus) {
              focusNode.requestFocus();
              onActivate?.call();
            }
          },
    child: child,
  );
}

/// Connects a text control to its field's label, description and error.
class FieldControl {
  const FieldControl({
    required this.focusNode,
    required this.label,
    required this.disabled,
    required this.controller,
  });
  final FocusNode focusNode;
  final String label;
  final bool disabled;
  final InputController controller;
  SdkInput input({bool multiline = false, String? placeholder}) => SdkInput(
    placeholder: placeholder,
    label: label,
    controller: controller,
    focusNode: focusNode,
    disabled: disabled,
    multiline: multiline,
  );
}

/// A form field: a control with its label, description and error message.
class SdkField extends StatefulWidget {
  const SdkField({
    super.key,
    required this.controller,
    required this.label,
    required this.builder,
    this.description,
    this.descriptions = const [],
    this.error,
    this.errors = const [],
    this.invalid,
    this.disabled = false,
    this.validator,
    this.validityFlags,
    this.required = false,
    this.requiredMessage = 'This field is required.',
  });
  final String label, requiredMessage;
  final String? description, error;
  final List<FieldText> descriptions;
  final List<FieldErrorMessage> errors;
  final bool? invalid;
  final bool disabled, required;
  final InputController controller;
  final String? Function(String)? validator;
  final Set<FieldValidity> Function(String)? validityFlags;
  final Widget Function(FieldControl control) builder;
  @override
  State<SdkField> createState() => _FieldState();
}

class _FieldState extends State<SdkField> {
  final node = FocusNode(), field = GlobalKey<FormFieldState<String>>();
  bool resetting = false;
  void sync() {
    if (!resetting) field.currentState?.didChange(widget.controller.value);
  }

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(sync);
  }

  @override
  void didUpdateWidget(SdkField old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(sync);
      widget.controller.addListener(sync);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) sync();
      });
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(sync);
    node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final disabled = w.disabled || SdkFieldSet.disabledOf(context);
    return ControllerFormField<String>(
      key: field,
      readValue: () => w.controller.value,
      enabled: !disabled,
      autovalidateMode: AutovalidateMode.onUserInteractionIfError,
      validator: (_) {
        if (disabled || w.invalid == false) return null;
        if (w.invalid == true) return w.error ?? 'Invalid value';
        final value = w.controller.value;
        if (w.required && value.isEmpty) return w.requiredMessage;
        return w.validator?.call(value);
      },
      resetController: () {
        resetting = true;
        try {
          w.controller.reset();
        } finally {
          resetting = false;
        }
      },
      builder: (state) {
        final error = w.invalid == true
            ? (w.error ?? 'Invalid value')
            : w.invalid == false
            ? null
            : state.errorText;
        final flags = <FieldValidity>{
          if (w.required && w.controller.value.isEmpty)
            FieldValidity.valueMissing,
          ...?w.validityFlags?.call(w.controller.value),
          if (error != null &&
              w.validator != null &&
              !(w.required && w.controller.value.isEmpty))
            FieldValidity.customError,
        };
        final messages = w.errors.where(
          (e) => e.shows(
            invalid: error != null,
            disabled: disabled,
            external: w.invalid != null,
            flags: flags,
          ),
        );
        final showDefault =
            error != null && !disabled && (w.errors.isEmpty || w.error != null);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SdkLabel(focusNode: node, disabled: disabled, child: Text(w.label)),
            Semantics(
              hint: [
                if (w.description != null) w.description!,
                ...w.descriptions.map((d) => d.text),
                if (showDefault) error,
                ...messages.map((m) => m.text),
              ].join(' '),
              child: w.builder(
                FieldControl(
                  focusNode: node,
                  label: w.label,
                  disabled: disabled,
                  controller: w.controller,
                ),
              ),
            ),
            if (w.description case final text?) Text(text),
            for (final d in w.descriptions) Text(d.text),
            if (showDefault) Semantics(liveRegion: true, child: Text(error)),
            for (final m in messages)
              Semantics(liveRegion: true, child: Text(m.text)),
          ],
        );
      },
    );
  }
}

/// Groups related fields so they read as one unit.
class SdkFieldGroup extends StatelessWidget {
  const SdkFieldGroup(this.children, {super.key});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: children,
  );
}

class _FieldSetScope extends InheritedWidget {
  const _FieldSetScope(this.disabled, this.name, {required super.child});
  final String name;
  final bool disabled;
  @override
  bool updateShouldNotify(_FieldSetScope oldWidget) =>
      disabled != oldWidget.disabled || name != oldWidget.name;
}

/// A set of fields with a legend that can disable all of them at once.
class SdkFieldSet extends StatelessWidget {
  const SdkFieldSet({
    super.key,
    required this.legend,
    this.legends = const [],
    required this.children,
    this.description,
    this.descriptions = const [],
    this.disabled = false,
  });
  final String legend;
  final List<FieldText> legends, descriptions;
  final String? description;
  final List<Widget> children;
  final bool disabled;

  /// Disables the primitives and controls in [child], as an authored field set.
  static Widget scope({
    required bool disabled,
    String name = '',
    required Widget child,
  }) => _FieldSetScope(
    disabled,
    name,
    child: ExcludeFocus(
      excluding: disabled,
      child: IgnorePointer(ignoring: disabled, child: child),
    ),
  );

  static String? legendOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_FieldSetScope>()?.name;
  static bool disabledOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_FieldSetScope>()?.disabled ??
      false;
  @override
  Widget build(BuildContext context) {
    final inactive = disabled || disabledOf(context);
    final name = [legend, ...legends.map((e) => e.text)].join(' ');
    return _FieldSetScope(
      inactive,
      name,
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        label: name,
        hint: [
          if (description != null) description!,
          ...descriptions.map((e) => e.text),
        ].join(" "),
        enabled: !inactive,
        child: SdkFieldGroup([
          ExcludeSemantics(child: Text(legend)),
          for (final e in legends) ExcludeSemantics(child: Text(e.text)),
          for (final d in descriptions) ExcludeSemantics(child: Text(d.text)),
          if (description case final value?)
            ExcludeSemantics(child: Text(value)),
          ExcludeFocus(
            excluding: inactive,
            child: IgnorePointer(
              ignoring: inactive,
              child: SdkFieldGroup(children),
            ),
          ),
        ]),
      ),
    );
  }
}
