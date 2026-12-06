import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream date-picker.test.ts cases that no other Dart
/// test checks. Typing goes through the input part's edit and commit, as a
/// renderer does on input and blur.
DateTime d(String iso) => parseCivilDate(iso)!;

final _today = d('2026-10-16');

typedef _Picker =
    PrimitiveInstance<
      SdkDatePickerOptions,
      List<String>,
      DatePickerApi,
      DatePickerParts
    >;

_Picker mount({
  bool range = false,
  List<DateTime> defaultValue = const [],
  bool defaultOpen = false,
  bool closeOnSelect = true,
  DateTime? max,
  bool Function(DateTime)? unavailable,
  int minDays = 1,
  int? maxDays,
  String? name,
  String? endName,
  bool disabled = false,
  bool readOnly = false,
  void Function(ValueChange<List<DateTime>, DatePickerReason>)? onValueChange,
  void Function(ValueChange<bool, DatePopupReason>)? onOpenChange,
}) {
  final instance = datePickerPrimitive.create(
    SdkDatePickerOptions.declarative(
      id: 'd',
      today: _today,
      range: range,
      defaultValue: defaultValue,
      defaultOpen: defaultOpen,
      closeOnSelect: closeOnSelect,
      max: max,
      unavailable: unavailable,
      minDays: minDays,
      maxDays: maxDays,
      name: name,
      endName: endName,
      disabled: disabled,
      readOnly: readOnly,
      onValueChange: onValueChange,
      onOpenChange: onOpenChange,
      presets: [
        DatePickerPreset(
          'p',
          range ? [d('2026-10-09'), d('2026-10-16')] : [d('2026-12-25')],
        ),
      ],
    ),
  );
  addTearDown(instance.dispose);
  return instance;
}

extension on _Picker {
  DatePickerInputState input([bool end = false]) => parts.input.resolve(end);
  DatePickerFormState hidden([bool end = false]) =>
      parts.hiddenInput.resolve(end);
  void type(String text, [bool end = false]) {
    input(end).edit(text);
    input(end).commit();
  }

  CalendarDayState day(String iso) =>
      parts.day.resolve(CalendarDayProps(d(iso)));
  DatePickerController get c => api.controller;
}

void main() {
  test(
    "a typed date in the locale's order becomes the value on blur, and shows in that format",
    () {
      final changes = <ValueChange<List<DateTime>, DatePickerReason>>[];
      final picker = mount(onValueChange: changes.add);
      picker.type('10/20/2026');
      expect(changes.last.value, [d('2026-10-20')]);
      expect(changes.last.reason, DatePickerReason.inputCommit);
      expect(picker.input().text, '10/20/2026');
      expect(picker.hidden().value, '2026-10-20');

      picker.type('Dec 3');
      expect(picker.context.state, ['2026-12-03']);
      expect(picker.input().text, '12/03/2026');
      expect(picker.c.calendar.month, d('2026-12-01'));
    },
  );

  test('German reads day first', () {
    final picker = mount();
    // The renderer passes the page's language to the calendar.
    picker.c.calendar.setInheritedLocale('de');
    picker.type('3.12.2026');
    expect(picker.context.state, ['2026-12-03']);
    expect(picker.input().text, '03.12.2026');
    expect(picker.parts.hint.resolve(null).placeholder, 'TT.MM.JJJJ');
  });

  test(
    "text that isn't a pickable date stays as typed and marks the input invalid until it's fixed",
    () {
      final picker = mount(
        defaultValue: [d('2026-10-16')],
        max: d('2026-10-31'),
        unavailable: (day) => day == d('2026-10-24'),
      );
      for (final text in ['32/45/2026', '11/02/2026', '10/24/2026']) {
        picker.type(text);
        expect(picker.input().text, text);
        expect(picker.input().invalid, isTrue);
        expect(picker.parts.root.resolve(null).invalid, isTrue);
        expect(picker.context.state, ['2026-10-16']);
      }
      picker.type('10/23/2026');
      expect(picker.input().invalid, isFalse);
      expect(picker.context.state, ['2026-10-23']);
    },
  );

  test('a new value from elsewhere replaces text being typed', () {
    final controller = DatePickerController(today: _today);
    controller.edit(0, 'nope');
    controller.commit(0);
    expect(controller.invalid(0), isTrue);
    controller.setValue([d('2026-11-05')]);
    expect(controller.text(0), '11/05/2026');
    expect(controller.invalid(0), isFalse);
  });

  test('a value set from code turns the calendar to it', () {
    final controller = DatePickerController(
      today: _today,
      initial: [d('2026-11-14')],
    );
    expect(controller.setValue([d('2026-12-25')]), isTrue);
    expect(controller.calendar.month, d('2026-12-01'));
  });

  test(
    'the calendar follows the value a binding writes, whatever onValueChange asked for',
    () {
      DatePickerController controlled(
        void Function(DatePickerController, DateTime) onValue,
      ) {
        late final DatePickerController picker;
        picker = DatePickerController(
          today: _today,
          controlled: true,
          initial: [d('2026-11-14')],
          onChange: (change) => onValue(picker, change.value.single),
        );
        return picker;
      }

      final bound = controlled((picker, value) {
        if (value == d('2026-12-25')) picker.setValue([d('2026-11-14')]);
      });
      bound.setValue([d('2026-12-25')]);
      bound.syncValue([d('2026-12-25')]);
      expect(bound.calendar.month, d('2026-12-01'));
      final redirected = controlled((picker, value) {
        if (value == d('2026-12-26')) picker.setValue([d('2027-01-04')]);
      });
      redirected.setValue([d('2026-12-26')]);
      redirected.syncValue([d('2026-12-26')]);
      expect(redirected.calendar.month, d('2026-12-01'));
    },
  );

  test('clearing the text clears the value', () {
    final picker = mount(defaultValue: [d('2026-10-16')]);
    picker.type('');
    expect(picker.context.state, isEmpty);
    expect(picker.hidden().value, '');
  });

  test(
    'picking a day sets the value and closes the popup, unless closeOnSelect is false',
    () {
      final opens = <ValueChange<bool, DatePopupReason>>[];
      final picker = mount(defaultOpen: true, onOpenChange: opens.add);
      picker.day('2026-10-20').press();
      expect(picker.context.state, ['2026-10-20']);
      expect(opens.last.value, isFalse);
      expect(opens.last.reason, DatePopupReason.itemPress);
      expect(picker.input().text, '10/20/2026');

      final open = mount(defaultOpen: true, closeOnSelect: false);
      open.day('2026-10-20').press();
      expect(open.parts.root.resolve(null).open, isTrue);
    },
  );

  test('the trigger opens and closes the popup, and names the date chosen', () {
    final picker = mount(defaultValue: [d('2026-10-16')]);
    final trigger = picker.parts.trigger.resolve(null);
    expect(trigger.label, 'Choose date, Friday, October 16, 2026');
    trigger.press();
    expect(picker.parts.root.resolve(null).open, isTrue);
    expect(picker.parts.trigger.resolve(null).open, isTrue);
    picker.parts.trigger.resolve(null).press();
    expect(picker.parts.root.resolve(null).open, isFalse);
  });

  test('a range takes each end from its own input, and waits for both', () {
    final changes = <List<DateTime>>[];
    final picker = mount(
      range: true,
      name: 'checkin',
      endName: 'checkout',
      onValueChange: (change) => changes.add(change.value),
    );
    picker.type('10/20/2026');
    expect(picker.context.state, isEmpty);
    expect(picker.input().text, '10/20/2026');
    // The calendar waits for the end too.
    expect(picker.day('2026-10-20').rangeStart, isTrue);
    picker.type('10/23/2026', true);
    expect(picker.context.state, ['2026-10-20', '2026-10-23']);
    expect(changes, hasLength(1));
    expect(
      (picker.hidden().name, picker.hidden().value),
      ('checkin', '2026-10-20'),
    );
    expect(
      (picker.hidden(true).name, picker.hidden(true).value),
      ('checkout', '2026-10-23'),
    );
  });

  test(
    'a range end before its start, or one that breaks the range rules, is invalid',
    () {
      final picker = mount(
        range: true,
        defaultValue: [d('2026-10-20'), d('2026-10-23')],
        maxDays: 5,
      );
      picker.type('10/10/2026', true);
      expect(picker.input(true).invalid, isTrue);
      picker.type('10/30/2026', true);
      expect(picker.input(true).invalid, isTrue);
      expect(picker.context.state, ['2026-10-20', '2026-10-23']);
      picker.type('10/22/2026', true);
      expect(picker.context.state, ['2026-10-20', '2026-10-22']);
    },
  );

  test('presets select their value and Clear clears it', () {
    final changes = <ValueChange<List<DateTime>, DatePickerReason>>[];
    final picker = mount(defaultOpen: true, onValueChange: changes.add);
    expect(picker.parts.preset.resolve(0).press(), isTrue);
    expect(changes.last.value, [d('2026-12-25')]);
    expect(changes.last.reason, DatePickerReason.presetPress);
    expect(picker.parts.preset.resolve(0).pressed, isTrue);
    expect(picker.c.calendar.month, d('2026-12-01'));
    expect(picker.parts.root.resolve(null).open, isFalse);
    expect(picker.parts.clear.resolve(null).press(), isTrue);
    expect(changes.last.value, isEmpty);
    expect(changes.last.reason, DatePickerReason.clearPress);
    expect(picker.parts.clear.resolve(null).hidden, isTrue);
  });

  test(
    "a preset with a date people can't pick is disabled and selects nothing",
    () {
      final changes = <Object>[];
      for (final picker in [
        mount(
          defaultOpen: true,
          onValueChange: changes.add,
          max: d('2026-11-30'),
        ),
        mount(
          defaultOpen: true,
          onValueChange: changes.add,
          unavailable: (day) => day == d('2026-12-25'),
        ),
      ]) {
        final preset = picker.parts.preset.resolve(0);
        expect(preset.disabled, isTrue);
        expect(preset.press(), isFalse);
        expect(picker.context.state, isEmpty);
        expect(picker.parts.root.resolve(null).open, isTrue);
      }
      expect(changes, isEmpty);
    },
  );

  test(
    "a range preset the range rules don't allow is disabled and selects nothing",
    () {
      final picker = mount(range: true, defaultOpen: true, maxDays: 7);
      expect(picker.parts.preset.resolve(0).disabled, isTrue);
      picker.parts.preset.resolve(0).press();
      expect(picker.context.state, isEmpty);
    },
  );

  test("a controller can't set a date people can't pick", () {
    final controller = DatePickerController(
      today: _today,
      max: d('2026-11-30'),
      unavailable: (day) => day == d('2026-10-24'),
    );
    expect(controller.setValue([d('2026-12-25')]), isFalse);
    expect(controller.setValue([d('2026-10-24')]), isFalse);
    expect(controller.value, isEmpty);
    expect(controller.setValue([d('2026-10-23')]), isTrue);
    final range = DatePickerController(today: _today, range: true, minDays: 3);
    expect(range.setValue([d('2026-10-20'), d('2026-10-21')]), isFalse);
    expect(range.setValue([d('2026-10-20'), d('2026-10-22')]), isTrue);
  });

  test(
    "a controller can't set text that isn't a date, and the value stays",
    () {
      final changes = <Object>[];
      final picker = mount(
        defaultValue: [d('2026-10-16')],
        onValueChange: (change) => changes.add(change.value),
      );
      final agent = datePickerPrimitive.agentActions!(
        picker.context.options,
        picker.api,
      );
      for (final text in ['25/12/2026', '2026-02-30', 'tomorrow']) {
        expect(
          agent['setValue']!([
            [text],
          ]),
          isFalse,
        );
      }
      expect(picker.context.state, ['2026-10-16']);
      expect(changes, isEmpty);
      expect(agent['setValue']!([<String>[]]), isTrue);

      final ranged = mount(
        range: true,
        defaultValue: [d('2026-10-20'), d('2026-10-22')],
      );
      final rangeAgent = datePickerPrimitive.agentActions!(
        ranged.context.options,
        ranged.api,
      );
      expect(
        rangeAgent['setValue']!([
          ['2026-10-21'],
        ]),
        isFalse,
      );
      expect(ranged.context.state, ['2026-10-20', '2026-10-22']);
    },
  );

  test(
    "a controller can't change a disabled or read-only picker, but the browser's restore can",
    () {
      for (final locked in [(true, false), (false, true)]) {
        final picker = mount(
          defaultValue: [d('2026-10-16')],
          disabled: locked.$1,
          readOnly: locked.$2,
        );
        expect(picker.c.setValue([d('2026-10-20')]), isFalse);
        expect(picker.context.state, ['2026-10-16']);
        expect(
          datePickerPrimitive.restore!(picker.api, ['2026-10-21']),
          isTrue,
        );
        expect(picker.context.state, ['2026-10-21']);
      }
    },
  );

  test('a form reset puts the default value back', () {
    final picker = mount(defaultValue: [d('2026-10-16')]);
    picker.type('11/01/2026');
    picker.api.reset();
    expect(picker.context.state, ['2026-10-16']);
    expect(picker.input().text, '10/16/2026');
  });

  test('a disabled fieldset disables it', () {
    final picker = mount();
    picker.context.setFormDisabled(true);
    expect(picker.input().disabled, isTrue);
    expect(picker.parts.root.resolve(null).disabled, isTrue);
    final day = picker.day('2026-10-16');
    expect(day.disabled, isTrue);
    expect(day.tabStop, isFalse);
    expect(day.press(), isFalse);
    picker.parts.trigger.resolve(null).press();
    expect(picker.parts.root.resolve(null).open, isFalse);
  });

  for (final (bound, bounds, month) in [
    ('min', (min: d('2027-03-15'), max: null), d('2027-03-01')),
    ('max', (min: null, max: d('2026-07-20')), d('2026-07-01')),
  ]) {
    test(
      "with nothing selected, an open after $bound moves shows today's month "
      'within the bounds',
      () {
        final picker = mount();
        picker.updateOptions(
          SdkDatePickerOptions.declarative(
            id: 'd',
            today: _today,
            min: bounds.min,
            max: bounds.max,
          ),
        );
        expect(picker.api.setOpen(true), isTrue);
        expect(picker.c.calendar.month, month);
        expect(picker.api.setOpen(false), isTrue);
        picker.updateOptions(
          SdkDatePickerOptions.declarative(id: 'd', today: _today),
        );
        expect(picker.api.setOpen(true), isTrue);
        expect(picker.c.calendar.month, d('2026-10-01'));
      },
    );
  }

  // Upstream's form validity is the controller's `validDraft`, which the
  // renderers hand the form.
  test("a date it holds that people can't pick is invalid and blocks its "
      'form', () {
    for (final (min, max, unavailable) in [
      (d('2026-10-20'), null, null),
      (null, d('2026-10-10'), null),
      (null, null, (DateTime day) => day == d('2026-10-16')),
    ]) {
      final picker = mount(name: 'due', defaultValue: [d('2026-10-16')])
        ..updateOptions(
          SdkDatePickerOptions.declarative(
            id: 'd',
            today: _today,
            name: 'due',
            defaultValue: [d('2026-10-16')],
            min: min,
            max: max,
            unavailable: unavailable,
          ),
        );
      expect(picker.context.state, ['2026-10-16']);
      expect(picker.input().invalid, isTrue);
      expect(picker.parts.root.resolve(null).invalid, isTrue);
      expect(picker.c.validDraft, isFalse);
    }

    final picker = mount(name: 'due', defaultValue: [d('2026-10-16')]);
    expect(picker.c.validDraft, isTrue);
    expect(picker.input().invalid, isFalse);
    picker.updateOptions(
      SdkDatePickerOptions.declarative(
        id: 'd',
        today: _today,
        name: 'due',
        min: d('2026-10-20'),
      ),
    );
    expect(picker.input().invalid, isTrue);
    expect(picker.c.validDraft, isFalse);
    picker.type('10/21/2026');
    expect(picker.input().invalid, isFalse);
    expect(picker.c.validDraft, isTrue);
  });

  test("a range marks the end it holds that people can't pick", () {
    final picker = mount(
      range: true,
      defaultValue: [d('2026-10-14'), d('2026-10-20')],
      max: d('2026-10-18'),
      defaultOpen: true,
    );
    expect(picker.input().invalid, isFalse);
    expect(picker.input(true).invalid, isTrue);
    expect(picker.c.validDraft, isFalse);
    expect(picker.day('2026-10-12').press(), isTrue);
    expect(picker.c.validDraft, isFalse);
  });
}
