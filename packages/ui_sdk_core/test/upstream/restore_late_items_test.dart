import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream restore-late-items.test.ts cases: a list
/// restored from saved keys before its items arrive takes them once they do,
/// unless something newer set the value first.
///
/// Dart lists hold their value as keys, so upstream's object values `one` and
/// `two` are the keys `1` and `2` here: a restored key holds its place, and
/// is submitted, until its item arrives, then shows the item's label. A Dart
/// list refuses a write of a key with no item, so the cases that write `one`
/// before the restored items arrive start with `one`'s item already there.
const _one = SelectOption('1', 'One');
const _two = SelectOption('2', 'Two');
const _first = [_one];
const _second = [_two];
const _both = [_one, _two];

typedef _OnChange = void Function(ValueChange<List<String>, Object> change);

abstract class _List {
  List<String> get state;
  List<String> get submitted;
  bool setValue(List<String> keys);
  bool restoreFormState(String saved);
  void reset();

  /// Supplies the items, as an owner's next options or newly mounted parts.
  Future<void> supply(List<SelectOption> items, {_OnChange? onValueChange});
  void dispose();
}

class _Select implements _List {
  _Select(this.multiple, List<SelectOption> items, _OnChange? onValueChange)
    : i = selectPrimitive.create(_options(multiple, items, onValueChange));
  static SdkSelectOptions _options(
    bool multiple,
    List<SelectOption> items,
    _OnChange? onValueChange,
  ) => SdkSelectOptions.declarative(
    id: 'select',
    items: items,
    multiple: multiple,
    onValueChange: onValueChange,
  );
  final bool multiple;
  final PrimitiveInstance<
    SdkSelectOptions,
    List<String>,
    SelectApi,
    SelectParts
  >
  i;
  @override
  List<String> get state => i.context.state;
  @override
  List<String> get submitted => i.parts.formInput.resolve(null).values;
  @override
  bool setValue(List<String> keys) => i.api.setValue(keys);
  @override
  bool restoreFormState(String saved) => i.api.restoreFormState(saved);
  @override
  void reset() => i.api.reset();
  @override
  Future<void> supply(List<SelectOption> items, {_OnChange? onValueChange}) {
    i.updateOptions(_options(multiple, items, onValueChange));
    return Future<void>.delayed(Duration.zero);
  }

  @override
  void dispose() => i.dispose();
}

class _Combobox implements _List {
  _Combobox(this.multiple, List<SelectOption> items, _OnChange? onValueChange)
    : i = comboboxPrimitive.create(_options(multiple, items, onValueChange));
  static SdkComboboxOptions _options(
    bool multiple,
    List<SelectOption> items,
    _OnChange? onValueChange,
  ) => SdkComboboxOptions.declarative(
    id: 'combobox',
    items: items,
    multiple: multiple,
    onValueChange: onValueChange,
  );
  final bool multiple;
  final PrimitiveInstance<
    SdkComboboxOptions,
    List<String>,
    ComboboxApi,
    ComboboxParts
  >
  i;
  @override
  List<String> get state => i.context.state;
  @override
  List<String> get submitted => i.parts.formInput.resolve(null).values;
  @override
  bool setValue(List<String> keys) => i.api.setValue(keys);
  @override
  bool restoreFormState(String saved) => i.api.restoreFormState(saved);
  @override
  void reset() => i.api.reset();
  @override
  Future<void> supply(List<SelectOption> items, {_OnChange? onValueChange}) {
    i.updateOptions(_options(multiple, items, onValueChange));
    return Future<void>.delayed(Duration.zero);
  }

  @override
  void dispose() => i.dispose();
}

/// A listbox's items are its mounted item parts, so supplying items mounts
/// the ones not there yet.
class _Listbox implements _List {
  _Listbox(bool multiple, List<SelectOption> items, _OnChange? onValueChange)
    : i = listboxPrimitive.create(
        SdkListboxOptions.declarative(
          multiple: multiple,
          onValueChange: onValueChange,
        ),
      ) {
    _mount(items);
  }
  final PrimitiveInstance<
    SdkListboxOptions,
    List<String>,
    ListboxApi,
    ListboxParts
  >
  i;
  final _mounted = <String>{};
  void _mount(List<SelectOption> items) {
    for (final item in items) {
      if (!_mounted.add(item.value)) continue;
      i.mountPart('item').update(const {}, {
        'value': item.value,
        'label': item.label,
        'disabled': false,
      }, const {});
    }
  }

  @override
  List<String> get state => i.context.state;
  @override
  List<String> get submitted => i.parts.formInput.resolve(null).values;
  @override
  bool setValue(List<String> keys) => i.api.setValue(keys);
  @override
  bool restoreFormState(String saved) => i.api.restoreFormState(saved);
  @override
  void reset() => i.api.reset();
  @override
  Future<void> supply(List<SelectOption> items, {_OnChange? onValueChange}) {
    _mount(items);
    return Future<void>.delayed(Duration.zero);
  }

  @override
  void dispose() => i.dispose();
}

typedef _Create =
    _List Function(
      bool multiple,
      List<SelectOption> items,
      _OnChange? onValueChange,
    );

void main() {
  final disposers = <void Function()>[];
  tearDown(() {
    for (final dispose in disposers) {
      dispose();
    }
    disposers.clear();
  });

  final lists = <String, _Create>{
    'select': (m, items, on) => _Select(m, items, on),
    'combobox': (m, items, on) => _Combobox(m, items, on),
    'listbox': (m, items, on) => _Listbox(m, items, on),
  };

  for (final MapEntry(key: name, value: create) in lists.entries) {
    for (final multiple in [false, true]) {
      group('a $name, multiple: $multiple', () {
        // Items mount in a microtask, as rendered parts do.
        Future<_List> created({
          List<SelectOption> items = const [],
          _OnChange? onValueChange,
        }) async {
          final list = create(multiple, items, onValueChange);
          disposers.add(list.dispose);
          await Future<void>.delayed(Duration.zero);
          return list;
        }

        Future<_List> restored(
          List<String> keys, {
          List<SelectOption> items = const [],
          _OnChange? onValueChange,
        }) async {
          final list = await created(
            items: items,
            onValueChange: onValueChange,
          );
          list.restoreFormState('[${keys.map((key) => '"$key"').join(',')}]');
          return list;
        }

        test(
          "restored before its items arrive takes the items' values",
          () async {
            final list = await restored(['2']);
            await list.supply(_both);
            expect(list.state, ['2']);
          },
        );

        test(
          "submits the saved keys while their items haven't arrived",
          () async {
            final list = await restored(['2']);
            expect(list.submitted, ['2']);
          },
        );

        test(
          'keeps a canceled restore canceled once the items arrive',
          () async {
            void onValueChange(ValueChange<List<String>, Object> change) {
              if (change.reason
                  case SelectReason.restore || ListboxReason.restore) {
                change.cancel();
              }
            }

            final list = await restored(['2'], onValueChange: onValueChange);
            await list.supply(_both, onValueChange: onValueChange);
            expect(list.state, isEmpty);
          },
        );

        test(
          'keeps a value a callback set during the restore once the items arrive',
          () async {
            late _List list;
            list = await created(
              items: _first,
              onValueChange: (change) {
                if (change.reason
                    case SelectReason.restore || ListboxReason.restore) {
                  list.setValue(['1']);
                }
              },
            );
            list.restoreFormState('["2"]');
            await list.supply(_both);
            expect(list.state, ['1']);
          },
        );

        test(
          'keeps a newer write of the same value once the items arrive',
          () async {
            final list = await restored(['2']);
            list.setValue(['2']);
            await list.supply(_both);
            expect(list.state, ['2']);
          },
        );

        test(
          'keeps a newer write of another value once the items arrive',
          () async {
            final list = await restored(['2'], items: _first);
            expect(list.setValue(['1']), isTrue);
            await list.supply(_both);
            expect(list.state, ['1']);
          },
        );

        test('keeps a form reset once the items arrive', () async {
          final list = await restored(['2']);
          list.reset();
          await list.supply(_both);
          expect(list.state, isEmpty);
        });

        // A disposed Dart primitive refuses new options, so nothing more
        // arrives to fill the restored key.
        test('stops waiting for the items once destroyed', () async {
          final list = await restored(['2']);
          list.dispose();
          await Future<void>.delayed(Duration.zero);
          expect(list.state, ['2']);
        });

        if (multiple) {
          test('keeps the items already restored as the rest arrive', () async {
            final list = await restored(['1', '2'], items: _first);
            await list.supply(_second);
            expect(list.state, ['1', '2']);
          });
        } else {
          test('waits only for the first saved key', () async {
            final list = await restored(['1', '2']);
            await list.supply(_first);
            expect(list.state, ['1']);
          });
        }
      });
    }
  }

  test(
    "a combobox shows its restored item's label as the item arrives, with no query change",
    () async {
      final heard = <String>[];
      SdkComboboxOptions options({List<SelectOption> items = const []}) =>
          SdkComboboxOptions.declarative(
            id: 'combobox',
            items: items,
            onQueryChange: (change) {
              heard.add(change.value);
              change.cancel();
            },
          );
      final i = comboboxPrimitive.create(options());
      disposers.add(i.dispose);
      i.api.restoreFormState('["2"]');
      heard.clear();
      i.updateOptions(options(items: _both));
      await Future<void>.delayed(Duration.zero);
      expect(i.api.controller.query, 'Two');
      expect(heard, isEmpty);
    },
  );
}
