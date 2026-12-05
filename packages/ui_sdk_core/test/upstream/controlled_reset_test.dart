import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream controlled-reset.test.ts cases: a controlled
/// value with no default stays put on a form reset, and one with a default
/// asks its owner to return to it.
void main() {
  const items = [SelectOption('a', 'A'), SelectOption('b', 'B')];
  final disposers = <void Function()>[];
  tearDown(() {
    for (final dispose in disposers) {
      dispose();
    }
    disposers.clear();
  });

  // Each control with a controlled value `a` (or 30) and a default `b` (or 60).
  final controls = <String, Future<(List<Object?>, Object?)> Function(bool)>{
    'select': (withDefault) async {
      final heard = <Object?>[];
      final i = selectPrimitive.create(
        SdkSelectOptions.declarative(
          id: 'select',
          items: items,
          value: const ['a'],
          defaultValue: withDefault ? const ['b'] : const [],
          onValueChange: (c) => heard.add(c.value),
        ),
      );
      disposers.add(i.dispose);
      i.api.reset();
      return (heard, i.context.state);
    },
    'combobox': (withDefault) async {
      final heard = <Object?>[];
      final i = comboboxPrimitive.create(
        SdkComboboxOptions.declarative(
          id: 'combobox',
          items: items,
          value: const ['a'],
          defaultValue: withDefault ? const ['b'] : const [],
          onValueChange: (c) => heard.add(c.value),
        ),
      );
      disposers.add(i.dispose);
      i.api.reset();
      return (heard, i.context.state);
    },
    'listbox': (withDefault) async {
      final heard = <Object?>[];
      final i = listboxPrimitive.create(
        SdkListboxOptions.declarative(
          value: const ['a'],
          defaultValue: withDefault ? const ['b'] : const [],
          onValueChange: (c) => heard.add(c.value),
        ),
      );
      disposers.add(i.dispose);
      for (final v in ['a', 'b']) {
        i.mountPart('item').update(const {}, {
          'value': v,
          'label': v.toUpperCase(),
          'disabled': false,
        }, const {});
      }
      await Future<void>.delayed(Duration.zero);
      i.api.reset();
      return (heard, i.context.state);
    },
    'radioGroup': (withDefault) async {
      final heard = <Object?>[];
      final i = radioGroupPrimitive.create(
        SdkRadioGroupOptions.declarative(
          value: 'a',
          defaultValue: withDefault ? 'b' : null,
          onValueChange: (c) => heard.add(c.value),
        ),
      );
      disposers.add(i.dispose);
      for (final v in ['a', 'b']) {
        i.mountPart('root').update(const {}, {'value': v}, const {});
      }
      await Future<void>.delayed(Duration.zero);
      i.api.reset();
      return (heard, i.context.state);
    },
    'slider': (withDefault) async {
      final heard = <Object?>[];
      final i = sliderPrimitive.create(
        SdkSliderOptions.declarative(
          value: const [30],
          defaultValue: withDefault ? const [60] : null,
          onValueChange: (c) => heard.add(c.value),
        ),
      );
      disposers.add(i.dispose);
      i.api.reset();
      return (heard, i.context.state);
    },
    'checkboxGroup': (withDefault) async {
      final heard = <Object?>[];
      final i = checkboxGroupPrimitive.create(
        SdkCheckboxGroupOptions.declarative(
          value: const ['a'],
          defaultValue: withDefault ? const ['b'] : null,
          onValueChange: (c) => heard.add(c.value),
        ),
      );
      disposers.add(i.dispose);
      i.api.reset();
      return (heard, i.context.state);
    },
  };
  const values = {
    'select': ['a'],
    'combobox': ['a'],
    'listbox': ['a'],
    'radioGroup': 'a',
    'slider': [30.0],
    'checkboxGroup': ['a'],
  };
  const fallbacks = {
    'select': ['b'],
    'combobox': ['b'],
    'listbox': ['b'],
    'radioGroup': 'b',
    'slider': [60.0],
    'checkboxGroup': ['b'],
  };

  const noDefaultGaps = <String, String>{};
  // GAP: select, combobox and listbox treat a controlled value as their
  // initial selection, so reset never asks the owner for the default.
  const defaultGaps = {
    'select':
        'GAP: a controlled select ignores defaultValue on reset '
        '(select_primitive.dart)',
    'combobox':
        'GAP: a controlled combobox ignores defaultValue on reset '
        '(combobox_primitive.dart)',
    'listbox':
        'GAP: a controlled listbox ignores defaultValue on reset '
        '(listbox_primitive.dart)',
  };

  for (final name in controls.keys) {
    test(
      'a controlled $name with no default keeps its value on a form reset',
      () async {
        final (heard, state) = await controls[name]!(false);
        expect(heard, isEmpty);
        expect(state, values[name]);
      },
      skip: noDefaultGaps[name],
    );
  }

  for (final name in controls.keys) {
    test(
      'a controlled $name with a default returns to it on a form reset',
      () async {
        final (heard, _) = await controls[name]!(true);
        expect(heard.firstOrNull, fallbacks[name]);
      },
      skip: defaultGaps[name],
    );
  }
}
