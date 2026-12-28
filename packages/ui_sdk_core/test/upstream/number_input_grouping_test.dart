import 'package:intl/intl.dart';
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream number-input-grouping.test.ts cases. The
/// caret and selection cases are in the renderers' number input tests.
void main() {
  test('a focused field shows its value without group separators', () {
    final c = NumberInputController(initial: 1234567.5, step: 0.1);
    expect(c.text, '1,234,567.5');
    c.setFocused(true);
    expect(c.text, '1234567.5');
    c.setFocused(false);
    expect(c.text, '1,234,567.5');
  });

  test("a focused field keeps the locale's decimal separator", () {
    final c = NumberInputController(initial: 1234.5, step: 0.1, locale: 'de')
      ..setFocused(true);
    expect(c.text, '1234,5');
    c.setFocused(false);
    expect(c.text, '1.234,5');
  });

  test("a focused field ungroups the app's own format and a currency", () {
    final own = NumberInputController(
      initial: 1234567.5,
      format: NumberFormat('#,##0.00', 'de'),
    )..setFocused(true);
    expect(own.text, '1234567,50');
    final money = NumberInputController(
      initial: 1234.5,
      formatOptions: const NumberInputFormat(
        style: NumberInputStyle.currency,
        currency: 'USD',
      ),
    )..setFocused(true);
    expect(money.text, r'$1234.50');
  });

  test('a digit typed after a grouped value makes a larger number', () {
    final c = NumberInputController(initial: 1000)..setFocused(true);
    expect(c.acceptsDraft('${c.text}0'), isTrue);
    c.type('${c.text}0');
    expect(c.value, 10000);
    c.commitText();
    c.setFocused(false);
    expect(c.text, '10,000');
  });

  test('a step while focused shows the value without group separators', () {
    final c = NumberInputController(initial: 1999)..setFocused(true);
    c.key('ArrowUp');
    expect(c.text, '2000');
  });

  test('focus leaves the text being edited', () {
    final c = NumberInputController(initial: 1000)..type('1,00');
    c.setFocused(true);
    expect(c.text, '1,00');
    c.setFocused(false);
    expect(c.text, '1,00');
  });

  test("a comma where English doesn't group goes back to the value", () {
    final c = NumberInputController(initial: 1000)..setFocused(true);
    c.type('12,5');
    expect(c.value, 1000);
    c.commitText();
    c.setFocused(false);
    expect(c.value, 1000);
    expect(c.text, '1,000');
  });
}
