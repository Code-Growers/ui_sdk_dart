import 'package:flutter/widgets.dart';

/// Keeps Flutter's form value in sync with what the controller commits on reset.
class ControllerFormField<T> extends FormField<T> {
  const ControllerFormField({
    super.key,
    required this.readValue,
    required this.resetController,
    required super.builder,
    super.enabled,
    super.autovalidateMode,
    super.onSaved,
    super.validator,
  });

  final T? Function() readValue;
  final VoidCallback resetController;

  @override
  T? get initialValue => readValue();

  @override
  FormFieldState<T> createState() => _ControllerFormFieldState<T>();
}

class _ControllerFormFieldState<T> extends FormFieldState<T> {
  @override
  void reset() {
    (widget as ControllerFormField<T>).resetController();
    // FormField reads initialValue here, after the owner has accepted or vetoed
    // the reset, and clears its validation and user-interaction state.
    super.reset();
  }

  @override
  void didUpdateWidget(FormField<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    setValue((widget as ControllerFormField<T>).readValue());
  }
}

/// Persists the same serialized value as the native form. A controlled owner
/// can veto restoration, in which case its current value stays in the bucket.
mixin ControllerFormRestoration<W extends StatefulWidget>
    on State<W>, RestorationMixin<W> {
  late final _saved = RestorableString(serializedValue);
  bool _registered = false;
  String get serializedValue;
  void restoreValue(String saved);

  @override
  void restoreState(RestorationBucket? oldBucket, bool initialRestore) {
    final hasValue = bucket?.contains('value') == true;
    registerForRestoration(_saved, 'value');
    _registered = true;
    if (hasValue) restoreValue(_saved.value);
    saveFormState();
  }

  void saveFormState() {
    if (_registered) _saved.value = serializedValue;
  }

  @override
  void dispose() {
    _saved.dispose();
    super.dispose();
  }
}
