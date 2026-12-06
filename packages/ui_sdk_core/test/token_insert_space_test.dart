import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

// Upstream's Token Input `insertAt` (documented in e33b0117): a lone token
// gets a space after it unless whitespace follows, and the caret lands after
// that space. Text and multi-segment values are inserted as given.
void main() {
  const ada = InputToken(type: 'mention', value: 'ada', label: '@ada');

  test('a lone token at the end gets a space and the caret after it', () {
    final c = TokenInputController(initial: const [TokenText('Hi ')]);
    c.select(c.length, c.length);
    expect(c.insert([ada]), true);
    expect(c.label, 'Hi @ada ');
    expect((c.start, c.end), (5, 5));
  });

  test('a lone token before text that is not whitespace gets a space', () {
    final c = TokenInputController(initial: const [TokenText('Hi!')]);
    c.select(2, 2);
    c.insert([ada]);
    expect(c.label, 'Hi@ada !');
    expect(c.end, 4);
  });

  test('a lone token before a token gets a space', () {
    final c = TokenInputController(initial: const [ada]);
    c.select(0, 0);
    c.insert([ada]);
    expect(c.label, '@ada @ada');
  });

  test('a lone token before whitespace gets none', () {
    final c = TokenInputController(initial: const [TokenText('Hi there')]);
    c.select(2, 2);
    c.insert([ada]);
    expect(c.label, 'Hi@ada there');
    expect(c.end, 3);
  });

  test('a token inserted over a range gets a space after it', () {
    final c = TokenInputController(initial: const [TokenText('Hi @a!')]);
    c.select(3, 5);
    c.insert([ada]);
    expect(c.label, 'Hi @ada !');
    expect(c.end, 5);
  });

  test('text and values with more than one segment get no space', () {
    final c = TokenInputController();
    c.insert([const TokenText('x')]);
    c.insert([ada, const TokenText('y')]);
    expect(c.label, 'x@aday');
  });

  test('a raw replace inserts the token as given', () {
    final c = TokenInputController();
    c.replace(0, 0, [ada]);
    expect(c.label, '@ada');
  });

  test("a trigger menu's chosen token gets a space after it", () {
    final editor = TokenInputController();
    final menu = TriggerMenuController(editor, const [
      TriggerDefinition('@', items: [SelectOption('a', 'Ada')]),
    ]);
    addTearDown(menu.dispose);
    editor.insert([const TokenText('@a')]);
    expect(menu.choose(), true);
    expect(editor.value.first, isA<InputToken>());
    expect(editor.label, 'Ada ');
    expect(editor.end, 2);
  });
}
