import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream date-input.test.ts cases that the core
/// controller and primitive can express. Typing follows the renderers: a
/// focused segment selects its text, so the first character replaces it and
/// later ones append, and a full-width segment moves focus on.
void main() {
  String order(DateInputController c) => [
    for (var i = 0; i < c.parts.length; i++) ...[
      c.parts[i].name,
      if (i + 1 < c.parts.length) c.separatorAfter(i).trim(),
    ],
  ].where((s) => s.isNotEmpty).join(' ');

  String shown(DateInputController c) => [
    for (var i = 0; i < c.parts.length; i++)
      '${c.text(c.parts[i])}${c.separatorAfter(i)}',
  ].join().replaceAll(RegExp(r'\s'), ' ');

  group('segments', () {
    test("follow the locale's order, separators and clock", () {
      expect(
        order(DateInputController(locale: 'en-US', hourCycle: HourCycle.h12)),
        'month / day / year',
      );
      expect(
        order(DateInputController(locale: 'de-DE', hourCycle: HourCycle.h24)),
        'day . month . year',
      );
      expect(
        order(DateInputController(locale: 'ja-JP', hourCycle: HourCycle.h24)),
        'year / month / day',
      );
      final enMinute = DateInputController(
        locale: 'en-US',
        precision: DatePrecision.minute,
        hourCycle: HourCycle.h12,
      );
      expect(order(enMinute), 'month / day / year , hour : minute dayPeriod');
      expect(
        order(
          TimeInputController(
            locale: 'ko-KR',
            precision: DatePrecision.minute,
            hourCycle: HourCycle.h12,
          ),
        ),
        'dayPeriod hour : minute',
      );
      expect(
        order(
          TimeInputController(
            locale: 'en-GB',
            precision: DatePrecision.second,
            hourCycle: HourCycle.h24,
          ),
        ),
        'hour : minute : second',
      );
    });

    test("a digit that doesn't fit starts the segment over", () {
      final c = DateInputController();
      expect(c.edit(DatePart.month, '1'), isTrue);
      // The renderer appends the next digit to the segment's text.
      expect(c.edit(DatePart.month, '15'), isTrue);
      expect(c.number(DatePart.month), 5);
    });

    test('a separator moves on from a segment with a digit in it', () {
      final focused = <DatePart>[];
      final instance = dateInputPrimitive.create(
        const SdkDateInputOptions.declarative(id: 'due', name: 'due'),
      );
      addTearDown(instance.dispose);
      instance.api.bindFocusHandler(focused.add);
      final month = instance.parts.segment.resolve(DatePart.month);
      expect(month.edit('/'), isFalse);
      expect(focused, isEmpty);
      expect(month.edit('1/'), isTrue);
      expect(focused, [DatePart.day]);
      expect(instance.api.controller.number(DatePart.month), 1);
    });

    test('a zero waits for the digit after it', () {
      final c = DateInputController(initial: '2026-11-02');
      expect(c.edit(DatePart.day, '0'), isTrue);
      // Not done: the value keeps its day while the zero waits.
      expect(c.waiting, DatePart.day);
      expect(c.value, '2026-11-02');
      expect(c.edit(DatePart.day, '07'), isTrue);
      expect(c.number(DatePart.day), 7);
      expect(c.value, '2026-11-07');
    });

    test('arrow keys wrap within a segment and leave the others alone', () {
      final c = DateInputController(
        initial: '2026-12-31T23:59',
        precision: DatePrecision.minute,
        hourCycle: HourCycle.h24,
      );
      c.step(DatePart.minute, 1);
      expect(c.value, '2026-12-31T23:00');
      c.syncValue('2026-12-31T23:59');
      c.step(DatePart.month, 1);
      expect(c.value, '2026-01-31T23:59');
    });

    test("a day past its month's end becomes the month's last day", () {
      final c = DateInputController(initial: '2026-01-31');
      c.step(DatePart.month, 1);
      expect(c.value, '2026-02-28');
      final leap = DateInputController(initial: '2028-01-31');
      leap.step(DatePart.month, 1);
      expect(leap.value, '2028-02-29');
    });

    test('a 12 hour clock keeps AM and PM apart from the hour', () {
      TimeInputController at(String v) =>
          TimeInputController(initial: v, hourCycle: HourCycle.h12);
      expect(at('00:30').number(DatePart.hour), 12);
      expect(at('00:30').number(DatePart.dayPeriod), 0);
      expect(at('12:30').number(DatePart.hour), 12);
      expect(at('12:30').number(DatePart.dayPeriod), 1);
      expect(at('13:05').value, '13:05');
      final c = TimeInputController(hourCycle: HourCycle.h12);
      c.edit(DatePart.hour, '12');
      c.edit(DatePart.minute, '00');
      expect(c.value, isNull, reason: 'no period yet');
      c.edit(DatePart.dayPeriod, 'a');
      expect(c.value, '00:00');
    });

    test("values take the input's shape", () {
      expect(
        (DateInputController()..setValue('2026-11-02')).value,
        '2026-11-02',
      );
      expect(
        (DateInputController()..setValue('2026-11-02T14:30:15')).value,
        '2026-11-02',
      );
      expect(
        (DateInputController(
          precision: DatePrecision.minute,
          hourCycle: HourCycle.h24,
        )..setValue('2026-11-02')).value,
        '2026-11-02T00:00',
      );
      expect(DateInputController().setValue('2026-02-30'), isFalse);
      expect(
        (TimeInputController(
          precision: DatePrecision.second,
          hourCycle: HourCycle.h24,
        )..setValue('14:30:15')).value,
        '14:30:15',
      );
      expect(
        TimeInputController(hourCycle: HourCycle.h24).setValue('25:00'),
        isFalse,
      );
    });

    test('a bound with a date alone takes the whole day', () {
      DateInputController dateTime(String v, {String? min, String? max}) =>
          DateInputController(
            initial: v,
            precision: DatePrecision.minute,
            hourCycle: HourCycle.h24,
            min: min,
            max: max,
          );
      expect(dateTime('2026-12-31T23:59', max: '2026-12-31').invalid, isFalse);
      expect(dateTime('2026-12-31T23:59', min: '2026-12-31').invalid, isFalse);
      expect(dateTime('2027-01-01T00:00', max: '2026-12-31').invalid, isTrue);
      final time = TimeInputController(
        initial: '09:00',
        hourCycle: HourCycle.h24,
        min: '09:30:00',
      );
      expect(time.invalid, isTrue);
      expect(
        TimeInputController(
          initial: '09:30',
          hourCycle: HourCycle.h24,
          min: '09:30:00',
        ).invalid,
        isFalse,
      );
    });
  });

  group('date input', () {
    test(
      "shows its value in the locale's segments and submits the ISO date",
      () {
        final instance = dateInputPrimitive.create(
          const SdkDateInputOptions.declarative(
            id: 'd',
            locale: 'en-US',
            defaultValue: '2026-11-02',
            name: 'start',
          ),
        );
        addTearDown(instance.dispose);
        expect(shown(instance.api.controller), '11/02/2026');
        expect(instance.parts.hiddenInput.resolve(null).value, '2026-11-02');
        expect(instance.parts.hiddenInput.resolve(null).name, 'start');
      },
    );

    test('arrow and page keys step the segment, and left and right move', () {
      final focused = <DatePart>[];
      final instance = dateInputPrimitive.create(
        const SdkDateInputOptions.declarative(
          id: 'd',
          locale: 'en-US',
          defaultValue: '2026-11-02',
        ),
      );
      addTearDown(instance.dispose);
      instance.api.bindFocusHandler(focused.add);
      final day = instance.parts.segment.resolve(DatePart.day);
      day.key('ArrowUp');
      expect(instance.context.state, '2026-11-03');
      instance.parts.segment.resolve(DatePart.day).key('PageDown');
      expect(instance.context.state, '2026-11-26');
      instance.parts.segment.resolve(DatePart.day).key('Home');
      expect(instance.context.state, '2026-11-01');
      instance.parts.segment.resolve(DatePart.day).key('ArrowRight');
      expect(focused.last, DatePart.year);
      instance.parts.segment.resolve(DatePart.day).key('ArrowLeft');
      expect(focused.last, DatePart.month);
    });

    test("a partly filled date is a bad input until it's whole", () {
      final c = DateInputController(locale: 'en-US');
      expect(c.invalid, isFalse);
      c.edit(DatePart.month, '4');
      expect(c.value, isNull);
      expect(c.invalid, isTrue);
    });

    test('a value outside the bounds or on an unavailable date is invalid', () {
      final instance = dateInputPrimitive.create(
        SdkDateInputOptions.declarative(
          id: 'd',
          locale: 'en-US',
          defaultValue: '2026-11-02',
          min: '2026-11-05',
          unavailable: (date) => date == DateTime.utc(2026, 11, 10),
        ),
      );
      addTearDown(instance.dispose);
      expect(instance.parts.root.resolve(null).invalid, isTrue);
      expect(instance.parts.segment.resolve(DatePart.month).invalid, isTrue);
      instance.api.setValue('2026-11-06');
      expect(instance.parts.root.resolve(null).invalid, isFalse);
      instance.api.setValue('2026-11-10');
      expect(instance.parts.root.resolve(null).invalid, isTrue);
    });

    test('a date and time adds hour, minute and AM/PM', () {
      final c = DateInputController(
        locale: 'en-US',
        initial: '2026-11-02T14:05',
        precision: DatePrecision.minute,
      );
      expect(shown(c), '11/02/2026, 02:05 PM');
      c.edit(DatePart.dayPeriod, 'a');
      expect(c.value, '2026-11-02T02:05');
    });

    test('pasting a whole date sets it', () {
      final c = DateInputController(locale: 'en-US');
      expect(c.setValue('12/25/2026', reason: DateInputReason.paste), isTrue);
      expect(c.value, '2026-12-25');
    });

    test("pasting a date in the locale's order sets it", () {
      final c = DateInputController(locale: 'en-GB');
      expect(c.setValue('25/12/2026', reason: DateInputReason.paste), isTrue);
      expect(c.value, '2026-12-25');
    });

    test('pasting a time as the locale writes it sets it', () {
      for (final (locale, text, value) in [
        ('en-US', '7:05 PM', '19:05'),
        ('en-US', '07:05 pm', '19:05'),
        ('en-US', '7:05\u202fPM', '19:05'),
        ('en-US', '12:30 AM', '00:30'),
        ('en-US', '7:05', '07:05'),
        ('zh-CN', '下午7:05', '19:05'),
        ('de-DE', '7:05 PM', '19:05'),
      ]) {
        final c = TimeInputController(locale: locale);
        expect(c.setValue(text, reason: DateInputReason.paste), isTrue);
        expect(c.value, value, reason: '$locale $text');
      }
      for (final (text, value) in [('7:05 PM', '19:05'), ('7:05 f', '19:05')]) {
        // Scottish Gaelic's names.
        final c = TimeInputController(amLabel: 'm', pmLabel: 'f');
        expect(c.setValue(text, reason: DateInputReason.paste), isTrue);
        expect(c.value, value);
      }
      final c = TimeInputController(locale: 'en-US');
      for (final text in ['13:05 PM', '0:05 AM', '25:00', '7:75', 'noon']) {
        expect(c.setValue(text, reason: DateInputReason.paste), isFalse);
      }
      expect(c.setValue('7:05 PM'), isFalse, reason: 'only a paste');
      expect(c.value, isNull);
    });

    test('February 29 stays while its leap year is typed', () {
      // Types digits as the renderers do, moving on at a full segment.
      void type(DateInputController c, DatePart first, String digits) {
        var index = c.parts.indexOf(first);
        var text = '';
        for (final char in digits.split('')) {
          final part = c.parts[index];
          text += char;
          final accepted = c.edit(part, text);
          if (!accepted) text = c.text(part);
          if (accepted && text.length == c.width(part)) {
            index++;
            text = '';
          }
        }
      }

      for (final (locale, first, digits, value) in [
        ('en-US', DatePart.month, '02292028', '2028-02-29'),
        ('en-GB', DatePart.day, '29022028', '2028-02-29'),
        ('en-US', DatePart.month, '02292027', '2027-02-28'),
      ]) {
        final c = DateInputController(locale: locale);
        type(c, first, digits);
        expect(c.value, value, reason: '$locale $digits');
      }
      final c = DateInputController(locale: 'en-US', initial: '2028-02-29');
      type(c, DatePart.year, '2032');
      expect(c.value, '2032-02-29');
    });
  });

  group('time input', () {
    test("shows hours and minutes on the locale's clock", () {
      expect(
        shown(TimeInputController(locale: 'en-US', initial: '14:30')),
        '02:30 PM',
      );
      expect(
        shown(
          TimeInputController(
            locale: 'en-US',
            initial: '14:30',
            hourCycle: HourCycle.h24,
          ),
        ),
        '14:30',
      );
      expect(
        shown(
          TimeInputController(
            locale: 'en-US',
            initial: '14:30:15',
            precision: DatePrecision.second,
            hourCycle: HourCycle.h24,
          ),
        ),
        '14:30:15',
      );
    });

    test(
      'P chooses PM and A chooses AM where both local names start with P',
      () {
        for (final locale in ['ms-MY', 'lt-LT', 'lv-LV']) {
          final am = TimeInputController(
            initial: '09:30',
            hourCycle: HourCycle.h12,
            locale: locale,
          );
          expect(am.edit(DatePart.dayPeriod, 'p'), isTrue, reason: locale);
          expect(am.value, '21:30', reason: locale);
          final pm = TimeInputController(
            initial: '21:30',
            hourCycle: HourCycle.h12,
            locale: locale,
          );
          expect(pm.edit(DatePart.dayPeriod, 'a'), isTrue, reason: locale);
          expect(pm.value, '09:30', reason: locale);
        }
      },
    );

    test(
      'an empty segment starts at its first value on ArrowUp and its last on ArrowDown',
      () {
        final down = TimeInputController(hourCycle: HourCycle.h24);
        down.step(DatePart.minute, -1);
        expect(down.text(DatePart.minute), '59');
        final up = TimeInputController(hourCycle: HourCycle.h24);
        up.step(DatePart.minute, 1);
        expect(up.text(DatePart.minute), '00');
      },
    );

    test('a time after max is invalid', () {
      final c = TimeInputController(initial: '18:00', max: '17:30');
      expect(c.invalid, isTrue);
    });
  });
}
