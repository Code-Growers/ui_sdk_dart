import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets(
    'host dispatches modified editor shortcut and leaves plain typing alone',
    (tester) async {
      final registry = SdkShortcutRegistry();
      var hits = 0;
      registry.register(ShortcutBinding('ctrl+j', () => hits++));
      registry.register(ShortcutBinding('j', () => hits += 10));
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SdkShortcutHost(
            registry: registry,
            child: SdkInput(label: 'Query', controller: InputController()),
          ),
        ),
      );
      await tester.tap(find.byType(EditableText));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.keyJ);
      expect(hits, 0);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyJ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      expect(hits, 1);
    },
  );

  testWidgets(
    'punctuation held with Option matches by physical key when the layout types another character',
    (tester) async {
      final heard = <String>[];
      final registry = SdkShortcutRegistry()
        ..register(ShortcutBinding('alt+,', () => heard.add('settings')));
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SdkShortcutHost(
            registry: registry,
            child: const Focus(autofocus: true, child: SizedBox()),
          ),
        ),
      );
      await tester.pump();
      Future<void> press(String character, PhysicalKeyboardKey physical) async {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
        await tester.sendKeyDownEvent(
          LogicalKeyboardKey.comma,
          physicalKey: physical,
          character: character,
        );
        await tester.sendKeyUpEvent(
          LogicalKeyboardKey.comma,
          physicalKey: physical,
        );
        await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
      }

      await press('≤', PhysicalKeyboardKey.comma);
      expect(heard, ['settings']);
      // Another ASCII character on that key means the layout moved it.
      await press('w', PhysicalKeyboardKey.comma);
      expect(heard, ['settings']);
    },
  );
}
