import 'package:intl/intl.dart';
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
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
