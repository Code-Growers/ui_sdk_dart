import 'package:intl/intl.dart';
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test(
    'a new reset default leaves the current number and its draft intact',
    () {
      final changes = <NumberInputReason>[];
      late NumberInputController c;
      c = NumberInputController(
        initial: 7,
        controlled: true,
        onChange: (event) {
          changes.add(event.reason);
          c.syncValue(event.value);
        },
      );
      c.type('07.');
      c.setDefault(null);
      expect(c.text, '07.');
      expect(c.value, 7);
      expect(changes, isEmpty);
      expect(c.reset(), true);
      expect(c.value, isNull);
      expect(c.text, '');
      c.setDefault(1.5);
      expect(() => c.setDefault(double.nan), throwsArgumentError);
      expect(() => c.setDefault(double.infinity), throwsArgumentError);
      expect(c.reset(), true);
      expect(c.value, 1.5);
      expect(changes, [NumberInputReason.reset, NumberInputReason.reset]);
    },
  );

  test(
    'restoring reads serialized values independently of the editor locale',
    () {
      final changes = <NumberInputReason>[], formEvents = <NumberFormEvent>[];
      final c = NumberInputController(
        initial: 1,
        step: .25,
        locale: 'de',
        onChange: (event) {
          changes.add(event.reason);
          if (event.value == 3) event.cancel();
        },
      );
      c.listenFormEvents(formEvents.add);
      expect(c.restoreFormValue('2.51'), true);
      expect(c.text, '2,5');
      expect(c.restoreFormValue('3'), false);
      expect(c.value, 2.5);
      expect(c.restoreFormValue(''), true);
      expect(c.value, isNull);
      c.type('-');
      for (final invalid in ['NaN', 'Infinity', '2,5', 'bad']) {
        expect(c.restoreFormValue(invalid), false);
      }
      expect(c.text, '-');
      expect(changes, [
        NumberInputReason.restore,
        NumberInputReason.restore,
        NumberInputReason.restore,
      ]);
      expect(formEvents, isEmpty);
    },
  );

  test(
    'percent and currency options expose fine steps and honor explicit precision',
    () {
      final percent = NumberInputController(
        initial: 0.12,
        formatOptions: const NumberInputFormat(style: NumberInputStyle.percent),
      );
      final yen = NumberInputController(
        initial: 100,
        locale: 'en-US',
        formatOptions: const NumberInputFormat(
          style: NumberInputStyle.currency,
          currency: 'JPY',
        ),
      );
      expect(percent.text, '12%');
      expect(yen.text, '¥100');
      for (final c in [percent, yen]) {
        c.key('ArrowUp', alt: true);
        c.key('ArrowUp', alt: true);
        expect(c.parse(c.text), c.value);
      }
      expect(percent.text, '12.2%');
      expect(percent.value, 0.122);
      expect(yen.text, '¥100.2');
      expect(yen.value, 100.2);
      percent.setInheritedLocale('de');
      expect(percent.text, contains('12,2'));
      expect(percent.parse(percent.text), 0.122);
      final fixed = NumberInputController(
        initial: 0.12,
        formatOptions: const NumberInputFormat(
          style: NumberInputStyle.percent,
          maximumFractionDigits: 0,
        ),
      );
      fixed.key('ArrowUp', alt: true);
      expect(fixed.value, 0.121);
      expect(fixed.text, '12%');
      final cents = NumberInputController(
        formatOptions: const NumberInputFormat(
          style: NumberInputStyle.percent,
          minimumFractionDigits: 2,
        ),
      );
      cents.type('3.75%');
      cents.commitText();
      expect(cents.value, 0.0375);
      expect(cents.text, '3.75%');
      final currency = NumberInputController(
        initial: 1234.5,
        formatOptions: const NumberInputFormat(
          style: NumberInputStyle.currency,
          currency: 'USD',
          useGrouping: false,
        ),
      );
      expect(currency.text, r'$1234.50');
      expect(
        () => NumberInputController(
          formatOptions: const NumberInputFormat(
            style: NumberInputStyle.currency,
          ),
        ),
        throwsArgumentError,
      );
    },
  );

  test(
    'inheriting a locale refreshes formatting and preserves explicit formats and drafts',
    () {
      final edits = <double?>[];
      final c = NumberInputController(
        initial: 1.23456,
        step: 0.0001,
        onChange: (event) => edits.add(event.value),
      );
      expect(c.text, '1.23456');
      c.setInheritedLocale('de-DE');
      expect(c.text, '1,23456');
      expect(c.formValue, '1.23456');
      c.type('02,50');
      expect(c.value, 2.5);
      c.setInheritedLocale('fr');
      expect(c.text, '02,50');
      c.commitText();
      expect(c.text, '2,5');
      c.setInheritedLocale(null);
      expect(c.text, '2.5');
      expect(edits, [2.5]);
      final explicit = NumberInputController(locale: 'de', initial: 1.5);
      explicit.setInheritedLocale('en');
      expect(explicit.text, '1,5');
      final percent = NumberFormat.percentPattern('en');
      final own = NumberInputController(initial: 0.25, format: percent);
      own.setInheritedLocale('de');
      expect(own.format, same(percent));
      expect(own.text, '25%');
    },
  );

  test(
    'reset restores the exact default and distinguishes empty from omitted',
    () {
      final standalone = NumberInputController(defaultValue: 1.25, step: 1);
      expect(standalone.value, 1.25);
      standalone.stepBy(1);
      standalone.reset();
      expect(standalone.value, 1.25);
      final reasons = <NumberInputReason>[];
      final owned = NumberInputController(
        initial: 4,
        controlled: true,
        onChange: (event) => reasons.add(event.reason),
      );
      owned.syncValue(2);
      owned.type('02.0');
      expect(owned.reset(), false);
      expect(owned.text, '02.0');
      expect(reasons, isEmpty);

      var veto = true;
      late final NumberInputController empty;
      empty = NumberInputController(
        initial: 4,
        defaultValue: null,
        controlled: true,
        onChange: (event) {
          reasons.add(event.reason);
          empty.syncValue(event.value);
          if (veto) event.cancel();
        },
      );
      expect(empty.reset(), false);
      expect(empty.value, 4);
      veto = false;
      expect(empty.reset(), true);
      expect(empty.value, isNull);
      expect(empty.text, '');
      expect(reasons, [NumberInputReason.reset, NumberInputReason.reset]);
    },
  );

  test(
    'a change callback may replace a clamped edit and the commit reports its final value',
    () {
      late NumberInputController c;
      final commits = <double?>[];
      c = NumberInputController(
        initial: 4,
        min: 1,
        max: 12,
        onChange: (event) {
          if (event.value == 12) c.setValue(10);
        },
        onCommit: (value, _) => commits.add(value),
      );
      c.type('20');
      c.commitText();
      expect(c.value, 10);
      expect(commits, [10]);
      c.commitText();
      expect(commits, [10]);
    },
  );
  test(
    'controlled releases commit the accepted owner value and Enter reports an outstanding clamp',
    () async {
      final commits = <double?>[];
      final c = NumberInputController(
        initial: 4,
        min: 1,
        max: 12,
        controlled: true,
        onCommit: (value, _) => commits.add(value),
      );
      c.key('ArrowUp');
      // The owner kept its value by the end of the tick.
      await null;
      c.endInteraction();
      expect(commits, isEmpty);
      c.type('2');
      c.syncValue(2);
      c.type('20');
      c.commitText();
      c.syncValue(12);
      c.type('0');
      c.commitText();
      expect(commits, [12, 1]);
    },
  );
  test('a blur during a step cannot put the old draft back over the step', () {
    for (final entry in {'-': 5.0, '': 1.0, '4': 5.0}.entries) {
      late NumberInputController c;
      c = NumberInputController(
        initial: 4,
        min: -10,
        onChange: (event) {
          if (event.reason == NumberInputReason.stepKey) c.commitText();
        },
      );
      c.type(entry.key);
      c.key('ArrowUp');
      expect(c.value, entry.value, reason: entry.key);
    }
  });

  test(
    'owner echoes preserve typed digits and an external replacement wins the commit',
    () {
      final commits = <double?>[];
      final c = NumberInputController(
        initial: 4,
        controlled: true,
        onCommit: (value, _) => commits.add(value),
      );
      c.type('06.0');
      c.syncValue(6);
      expect(c.text, '06.0');
      c.syncValue(9.25);
      expect(c.text, '9.25');
      c.commitText();
      expect(c.value, 9.25);
      expect(commits, [9.25]);
      final changes = <double?>[];
      final empty = NumberInputController(
        initial: 4,
        controlled: true,
        onChange: (event) => changes.add(event.value),
      );
      empty.type('');
      empty.stepBy(1);
      expect(changes, [null, 1]);
    },
  );

  test(
    'default number and slider readouts show fine steps and preserve incoming fractions',
    () {
      expect(decimalsOf(1e-7), 7);
      expect(decimalsOf(2.5e-7), 8);
      expect(decimalsOf(5.0), 0);
      final input = NumberInputController(initial: 0, step: 0.0001);
      input.stepBy(1, size: NumberStep.small);
      expect(input.text, '0.00001');
      final slider = SliderController(min: 0, max: 10, step: 1);
      expect(slider.formatValue(1.25, locale: 'de'), '1,25');
      final precise = SliderController(min: 0, max: 1, step: 1e-7);
      expect(precise.formatValue(5e-7, locale: 'en'), '0.0000005');
      final ownFormat = NumberFormat('0.0', 'en');
      final configured = NumberInputController(
        initial: 1.234,
        step: 0.001,
        format: ownFormat,
      );
      expect(configured.text, '1.2');
      expect(ownFormat.maximumFractionDigits, 1);
    },
  );
  test(
    'localized edits round-trip signs, affixes, digits and fractional separators',
    () {
      expect(parseNumber('－１，２３４．５', locale: 'ja'), -1234.5);
      expect(parseNumber('﹢１２', locale: 'zh'), 12);
      expect(parseNumber('١٢٣٫٥', locale: 'ar_EG'), 123.5);
      expect(parseNumber('‎−۱۲', locale: 'fa'), -12);
      expect(parseNumber('１２３−', locale: 'en'), -123);
      expect(parseNumber('1 234,5', locale: 'fr'), 1234.5);
      expect(parseNumber('12.5', locale: 'fr'), 12.5);
      expect(parseNumber("1'234.5", locale: 'de_CH'), 1234.5);
      expect(parseNumber('1.234,5', locale: 'de'), 1234.5);
      expect(parseNumber('1,5.3', locale: 'de'), isNull);
      expect(isPartialNumber('1.5,', locale: 'en'), false);
      expect(isPartialNumber('−', allowNegative: false), false);
      final percent = NumberFormat.percentPattern('de');
      expect(parseNumber('12,1 %', format: percent), 0.121);
      final money = NumberFormat.currency(
        locale: 'en',
        symbol: r'$',
        customPattern: '¤#,##0.00;(¤#,##0.00)',
      );
      final c = NumberInputController(format: money, step: 0.01);
      expect(c.parse(money.format(-1234.56)), -1234.56);
      expect(c.acceptsDraft(r'($1'), true);
      expect(c.parse(r'($1'), isNull);
      expect(c.parse(r'$$x'), isNull);
    },
  );

  test('keyboard mode follows sign, step and explicit fraction display', () {
    final signed = NumberInputController(step: 0.01);
    expect(signed.inputMode(ios: true), NumberInputMode.text);
    expect(signed.inputMode(android: true), NumberInputMode.numeric);
    expect(signed.inputMode(), NumberInputMode.decimal);
    expect(
      NumberInputController(min: 0).inputMode(ios: true),
      NumberInputMode.numeric,
    );
    expect(
      NumberInputController(
        min: 0,
        format: NumberFormat.currency(locale: 'en', name: 'USD'),
      ).inputMode(android: true),
      NumberInputMode.decimal,
    );
  });
  test('cancelling an acknowledged step leaves no value or commit', () {
    late final NumberInputController c;
    var veto = true;
    final commits = <double?>[];
    c = NumberInputController(
      initial: 2,
      controlled: true,
      onChange: (event) {
        c.syncValue(event.value);
        if (veto) event.cancel();
      },
      onCommit: (value, _) => commits.add(value),
    );
    c.key('ArrowUp');
    c.endInteraction();
    expect(c.value, 2);
    expect(commits, isEmpty);
    veto = false;
    c.key('ArrowUp');
    c.endInteraction();
    expect(c.value, 3);
    expect(commits, [3]);
  });
  test('typed draft snaps on commit and stepping commits on release', () {
    final commits = <double?>[];
    final c = NumberInputController(
      initial: 2,
      min: 0,
      max: 5,
      step: 2,
      onCommit: (v, _) => commits.add(v),
    );
    c.type('9');
    expect(c.text, '9');
    expect(c.value, 2);
    c.commitText();
    expect(c.value, 4);
    expect(commits, [4]);
    c.key('ArrowDown');
    c.key('ArrowDown');
    expect(commits, [4]);
    c.endInteraction();
    expect(commits, [4, 0]);
    c.stepBy(1);
    c.endInteraction();
    expect(commits, [4, 0]);
    c.key('ArrowUp', alt: true);
    expect(c.value, 2.2);
    c.commitText();
    expect(c.value, 2.2);
  });
  test(
    'typed percent and currency use locale symbols and submit raw numbers',
    () {
      final percent = NumberInputController(
        format: NumberFormat.percentPattern('de'),
      );
      percent.type('12,5 %');
      expect(percent.value, 0.125);
      percent.commitText();
      expect(percent.formValue, '0.13');
      final money = NumberInputController(
        format: NumberFormat.currency(locale: 'en_US', symbol: r'$'),
        step: 0.01,
      );
      money.type(r'$1,234.56');
      money.commitText();
      expect(money.formValue, '1234.56');
    },
  );
  test('canceled writes restore text on commit and clear keeps null', () {
    final c = NumberInputController(
      initial: 1,
      onChange: (event) {
        if (event.value == 2) event.cancel();
      },
    );
    c.type('2');
    expect(c.value, 1);
    c.commitText();
    expect(c.text, '1');
    c.type('');
    c.commitText();
    expect(c.value, isNull);
    c.reset();
    expect(c.value, 1);
  });
}
