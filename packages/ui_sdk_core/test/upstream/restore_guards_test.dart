import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream restore-guards.test.ts cases: a public write
/// with the reason restore is refused by a disabled, read-only or
/// form-disabled control, while the browser's own form-state restore
/// (`restoreFormState`, upstream's `internal.restore`) lands on it, as it
/// does on a native control.
///
/// Dart lists hold their value as a list of keys, so upstream's `null` is an
/// empty list here, and their public `setValue` takes no reason: the guard is
/// what refuses it. Toggles, radio groups and checkbox groups take the reason.
///
/// A select's and a combobox's `setValue` is also how the app sets one in a
/// disabled field set, which stays possible, also when an agent's step runs the
/// app's handler. The agent's own step and undo are refused before they get here.
typedef _Guard = String;
const _guards = ['disabled', 'readOnly', 'formDisabled'];

abstract class _List {
  Object? get state;
  bool setValue(List<String> keys);
  bool restoreFormState(String saved);
  void setFormDisabled();
  void dispose();
}

class _Select implements _List {
  _Select(bool multiple, {bool disabled = false, bool readOnly = false})
    : i = selectPrimitive.create(
        SdkSelectOptions.declarative(
          id: 'select',
          items: const [SelectOption('a', 'a'), SelectOption('b', 'b')],
          multiple: multiple,
          disabled: disabled,
          readOnly: readOnly,
        ),
      );
  final PrimitiveInstance<
    SdkSelectOptions,
    List<String>,
    SelectApi,
    SelectParts
  >
  i;
  @override
  Object? get state => i.context.state;
  @override
  bool setValue(List<String> keys) => i.api.setValue(keys);
  @override
  bool restoreFormState(String saved) => i.api.restoreFormState(saved);
  @override
  void setFormDisabled() => i.context.setFormDisabled(true);
  @override
  void dispose() => i.dispose();
}

class _Combobox implements _List {
  _Combobox(bool multiple, {bool disabled = false, bool readOnly = false})
    : i = comboboxPrimitive.create(
        SdkComboboxOptions.declarative(
          id: 'combobox',
          items: const [SelectOption('a', 'a'), SelectOption('b', 'b')],
          multiple: multiple,
          disabled: disabled,
          readOnly: readOnly,
        ),
      );
  final PrimitiveInstance<
    SdkComboboxOptions,
    List<String>,
    ComboboxApi,
    ComboboxParts
  >
  i;
  @override
  Object? get state => i.context.state;
  @override
  bool setValue(List<String> keys) => i.api.setValue(keys);
  @override
  bool restoreFormState(String saved) => i.api.restoreFormState(saved);
  @override
  void setFormDisabled() => i.context.setFormDisabled(true);
  @override
  void dispose() => i.dispose();
}

class _Listbox implements _List {
  _Listbox(bool multiple, {bool disabled = false, bool readOnly = false})
    : i = listboxPrimitive.create(
        SdkListboxOptions.declarative(
          multiple: multiple,
          disabled: disabled,
          readOnly: readOnly,
        ),
      ) {
    for (final v in ['a', 'b']) {
      i.mountPart('item').update(const {}, {
        'value': v,
        'label': v,
        'disabled': false,
      }, const {});
    }
  }
  final PrimitiveInstance<
    SdkListboxOptions,
    List<String>,
    ListboxApi,
    ListboxParts
  >
  i;
  @override
  Object? get state => i.context.state;
  @override
  bool setValue(List<String> keys) => i.api.setValue(keys);
  @override
  bool restoreFormState(String saved) => i.api.restoreFormState(saved);
  @override
  void setFormDisabled() => i.context.setFormDisabled(true);
  @override
  void dispose() => i.dispose();
}

void main() {
  final disposers = <void Function()>[];
  tearDown(() {
    for (final dispose in disposers) {
      dispose();
    }
    disposers.clear();
  });

  // Items mount in a microtask, as rendered parts do.
  Future<T> created<T extends _List>(
    T Function(bool multiple, {bool disabled, bool readOnly}) create,
    bool multiple,
    _Guard? guard,
  ) async {
    final list = create(
      multiple,
      disabled: guard == 'disabled',
      readOnly: guard == 'readOnly',
    );
    disposers.add(list.dispose);
    await Future<void>.delayed(Duration.zero);
    if (guard == 'formDisabled') list.setFormDisabled();
    return list;
  }

  final lists = <String, _List Function(bool, {bool disabled, bool readOnly})>{
    'select': _Select.new,
    'combobox': _Combobox.new,
    'listbox': _Listbox.new,
  };

  final toggles = <String, dynamic Function({bool disabled, bool readOnly})>{
    'checkbox': ({bool disabled = false, bool readOnly = false}) =>
        checkboxPrimitive.create(
          SdkCheckboxOptions.declarative(
            disabled: disabled,
            readOnly: readOnly,
          ),
        ),
    'switch': ({bool disabled = false, bool readOnly = false}) =>
        switchPrimitive.create(
          SdkSwitchOptions.declarative(disabled: disabled, readOnly: readOnly),
        ),
  };

  dynamic toggle(String name, _Guard guard) {
    final dynamic i = toggles[name]!(
      disabled: guard == 'disabled',
      readOnly: guard == 'readOnly',
    );
    disposers.add(() => i.dispose());
    if (guard == 'formDisabled') i.context.setFormDisabled(true);
    return i;
  }

  PrimitiveInstance<
    SdkRadioGroupOptions,
    String?,
    RadioGroupApi,
    RadioGroupParts
  >
  radioGroup(_Guard? guard, {bool radioDisabled = false}) {
    final i = radioGroupPrimitive.create(
      SdkRadioGroupOptions.declarative(
        disabled: guard == 'disabled',
        readOnly: guard == 'readOnly',
      ),
    );
    disposers.add(i.dispose);
    if (guard == 'formDisabled') i.context.setFormDisabled(true);
    i.mountPart('root').update(const {}, {
      'value': 'a',
      'disabled': radioDisabled,
    }, const {});
    return i;
  }

  PrimitiveInstance<
    SdkCheckboxGroupOptions,
    List<String>,
    CheckboxGroupApi,
    CheckboxGroupParts
  >
  checkboxGroup(_Guard guard) {
    final i = checkboxGroupPrimitive.create(
      SdkCheckboxGroupOptions.declarative(disabled: guard == 'disabled'),
    );
    disposers.add(i.dispose);
    if (guard == 'formDisabled') i.context.setFormDisabled(true);
    return i;
  }

  group('a public write with the reason restore', () {
    for (final MapEntry(key: name, value: create) in lists.entries) {
      for (final multiple in [false, true]) {
        for (final guard in _guards) {
          final appSets = guard == 'formDisabled' && name != 'listbox';
          final does = appSets ? 'still sets' : 'is refused by';
          test('$does a $guard $name, multiple: $multiple', () async {
            final list = await created(create, multiple, guard);
            expect(list.setValue(['b']), appSets);
            expect(list.state, appSets ? ['b'] : isEmpty);
          });
        }
      }
    }

    for (final name in toggles.keys) {
      for (final guard in _guards) {
        test('is refused by a $guard $name', () {
          final i = toggle(name, guard);
          final Object next = name == 'checkbox' ? CheckState.checked : true;
          expect(i.api.setChecked(next, reason: CheckReason.restore), isFalse);
          expect(i.context.state, false);
        });
      }
    }

    for (final guard in _guards) {
      test('is refused by a $guard radio group', () {
        final i = radioGroup(guard);
        expect(i.api.setValue('a', reason: RadioReason.restore), isFalse);
        expect(i.context.state, isNull);
      });
    }

    test('is refused for a disabled radio', () {
      final i = radioGroup(null, radioDisabled: true);
      expect(i.api.setValue('a', reason: RadioReason.restore), isFalse);
      expect(i.context.state, isNull);
    });

    for (final guard in ['disabled', 'formDisabled']) {
      test('is refused by a $guard checkbox group', () {
        final i = checkboxGroup(guard);
        expect(i.api.setValue(['a'], reason: CheckReason.restore), isFalse);
        expect(i.context.state, isEmpty);
      });
    }
  });

  group("the browser's restore", () {
    for (final MapEntry(key: name, value: create) in lists.entries) {
      for (final multiple in [false, true]) {
        for (final guard in _guards) {
          test('lands on a $guard $name, multiple: $multiple', () async {
            final list = await created(create, multiple, guard);
            expect(list.restoreFormState('["b"]'), isTrue);
            expect(list.state, ['b']);
          });
        }
      }
    }

    for (final MapEntry(key: name, value: create) in lists.entries) {
      test(
        "of a value that isn't a list of keys selects nothing in a $name",
        () async {
          final list = await created(create, false, null);
          for (final saved in ['5', 'null', '{}']) {
            list.restoreFormState(saved);
            expect(list.state, isEmpty);
          }
        },
      );
    }

    for (final name in toggles.keys) {
      for (final guard in _guards) {
        test('lands on a $guard $name', () {
          final i = toggle(name, guard);
          expect(i.api.restoreFormState('true'), isTrue);
          expect(i.context.state, true);
        });
      }
    }

    for (final guard in _guards) {
      test('lands on a $guard radio group', () {
        final i = radioGroup(guard);
        expect(i.api.restoreFormState('a'), isTrue);
        expect(i.context.state, 'a');
      });
    }

    for (final guard in ['disabled', 'formDisabled']) {
      test('lands on a $guard checkbox group', () {
        final i = checkboxGroup(guard);
        expect(i.api.restoreFormState('a'), isTrue);
        expect(i.context.state, ['a']);
      });
    }
  });
}
