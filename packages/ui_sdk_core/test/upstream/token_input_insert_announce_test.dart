import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream token-input-insert-announce.test.ts cases.
///
/// Dart renderers announce through [TokenAnnouncements], which compares the
/// committed tokens by id, so every token an edit adds is announced however
/// the value it came in held it.
void main() {
  const ada = InputToken(type: 'mention', value: 'ada', label: '@ada');
  for (final (name, content) in [
    ('a token', const <TokenInputSegment>[ada]),
    ('a value holding a token', const <TokenInputSegment>[ada, TokenText(' ')]),
  ]) {
    test('inserting $name announces the token', () {
      final editor = TokenInputController(initial: const [TokenText('Hi ')]);
      final announcements = TokenAnnouncements(editor.value);
      editor.insert(content);
      expect(
        announcements.update(editor.value, (_) => 'mention of Ada'),
        'Inserted mention of Ada @ada',
      );
    });
  }
}
