import 'package:intl/intl.dart';
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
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
