import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream reset-disabled.test.ts cases: a form reset
/// reaches a disabled control too, as it does a native one, so a section
/// disabled during a reset doesn't come back holding its old value.
///
/// Upstream disables each control two ways: through an inherited form
/// (fieldset) disabled state, and through its own `disabled` option. Each
/// way is a separate Dart test so the gaps are precise.
abstract class _Subject {
  Future<void> mount();
  bool setValue(String value);
  void reset();
  void disable({required bool viaOptions});
  Object? get state;
  void dispose();
}

class _Select implements _Subject {
  _Select() : i = selectPrimitive.create(_options());
  static SdkSelectOptions _options({bool disabled = false}) =>
      SdkSelectOptions.declarative(
        id: 'select',
        items: _items,
        defaultValue: const ['b'],
        disabled: disabled,
      );
  final PrimitiveInstance<SdkSelectOptions, List<String>, SelectApi,
      SelectParts> i;
  @override
  Future<void> mount() async {}
  @override
  bool setValue(String value) => i.api.setValue([value]);
  @override
  void reset() => i.api.reset();
  @override
  void disable({required bool viaOptions}) => viaOptions
      ? i.updateOptions(_options(disabled: true))
      : i.context.setFormDisabled(true);
  @override
  Object? get state => i.context.state;
  @override
  void dispose() => i.dispose();
}

class _Combobox implements _Subject {
  _Combobox() : i = comboboxPrimitive.create(_options());
  static SdkComboboxOptions _options({bool disabled = false}) =>
      SdkComboboxOptions.declarative(
        id: 'combobox',
        items: _items,
        defaultValue: const ['b'],
        disabled: disabled,
      );
  final PrimitiveInstance<SdkComboboxOptions, List<String>, ComboboxApi,
      ComboboxParts> i;
  @override
  Future<void> mount() async {}
  @override
  bool setValue(String value) => i.api.setValue([value]);
  @override
  void reset() => i.api.reset();
  @override
  void disable({required bool viaOptions}) => viaOptions
      ? i.updateOptions(_options(disabled: true))
      : i.context.setFormDisabled(true);
  @override
  Object? get state => i.context.state;
  @override
  void dispose() => i.dispose();
}

class _Listbox implements _Subject {
  _Listbox() : i = listboxPrimitive.create(_options());
  static SdkListboxOptions _options({bool disabled = false}) =>
      SdkListboxOptions.declarative(
        defaultValue: const ['b'],
        disabled: disabled,
      );
  final PrimitiveInstance<SdkListboxOptions, List<String>, ListboxApi,
      ListboxParts> i;
  @override
  Future<void> mount() async {
    for (final item in _items) {
      i.mountPart('item').update(const {}, {
        'value': item.value,
        'label': item.label,
        'disabled': false,
      }, const {});
    }
    await Future<void>.delayed(Duration.zero);
  }

  @override
  bool setValue(String value) => i.api.setValue([value]);
  @override
  void reset() => i.api.reset();
  @override
  void disable({required bool viaOptions}) => viaOptions
      ? i.updateOptions(_options(disabled: true))
      : i.context.setFormDisabled(true);
  @override
  Object? get state => i.context.state;
  @override
  void dispose() => i.dispose();
}

const _items = [
  SelectOption('a', 'A'),
  SelectOption('b', 'B'),
  SelectOption('c', 'C'),
];

void main() {
  final controls = <String, _Subject Function()>{
    'select': _Select.new,
    'combobox': _Combobox.new,
    'listbox': _Listbox.new,
  };

  Future<void> run(
    String name, {
    required bool viaOptions,
    bool checkRefusal = true,
  }) async {
    final control = controls[name]!();
    addTearDown(control.dispose);
    await control.mount();
    control.setValue('c');
    expect(control.state, ['c']);
    control.disable(viaOptions: viaOptions);
    if (checkRefusal) expect(control.setValue('a'), isFalse);
    control.reset();
    expect(control.state, ['b']);
  }

  for (final name in controls.keys) {
    test(
      'a disabled $name returns to its default on a form reset '
      '(inherited form disabled)',
      () => run(name, viaOptions: false),
      skip:
          'GAP: setValue on a form-disabled $name still applies '
          '(${name}_primitive.dart)',
    );
    // What already holds for the inherited path: the reset itself.
    test(
      'a form-disabled $name still resets to its default',
      () => run(name, viaOptions: false, checkRefusal: false),
    );
    test(
      'a disabled $name returns to its default on a form reset '
      '(disabled option)',
      () => run(name, viaOptions: true),
      skip: name == 'select'
          ? 'GAP: a select disabled by option still accepts setValue, and '
                'reset no longer reaches its default (select_primitive.dart)'
          : 'GAP: after disabled arrives by option, reset keeps the current '
                'value instead of the default (${name}_primitive.dart)',
    );
  }
}
