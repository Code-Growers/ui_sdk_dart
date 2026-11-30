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
}
