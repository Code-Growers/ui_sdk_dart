import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets(
    'keyboard paste, undo and redo report the native OTP edit reason',
    (tester) async {
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.getData') return {'text': '３-٤'};
        if (call.method == 'Clipboard.hasStrings') return {'value': true};
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      final reasons = <OtpReason?>[];
      final c = OtpController(
        initial: '12',
        length: 4,
        onChange: (event) => reasons.add(event.reason),
      );
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          builder: (_, _) => Center(
            child: SdkOtpInput(controller: c, label: 'Code'),
          ),
        ),
      );
      await tester.showKeyboard(find.byType(EditableText));
      await tester.pump(const Duration(seconds: 1));
      Future<void> shortcut(
        LogicalKeyboardKey key, {
        bool shift = false,
      }) async {
        final modifier = defaultTargetPlatform == TargetPlatform.macOS
            ? LogicalKeyboardKey.metaLeft
            : LogicalKeyboardKey.controlLeft;
        await tester.sendKeyDownEvent(modifier);
        if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyEvent(key);
        if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyUpEvent(modifier);
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
      }

      await shortcut(LogicalKeyboardKey.keyV);
      expect(c.value, '1234');
      expect(reasons, [OtpReason.paste]);
      await shortcut(LogicalKeyboardKey.keyZ);
      expect(c.value, '12');
      await shortcut(LogicalKeyboardKey.keyZ, shift: true);
      expect(c.value, '1234');
      expect(reasons, [OtpReason.paste, OtpReason.undo, OtpReason.redo]);
    },
    variant: TargetPlatformVariant({
      TargetPlatform.macOS,
      TargetPlatform.windows,
    }),
  );

  testWidgets(
    'one editor handles formatted codes and rejects invalid replacements',
    (tester) async {
      final commits = <String>[];
      final c = OtpController(length: 4, onCommit: (v, _) => commits.add(v));
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, __, ___) => Center(
              child: SdkOtpInput(controller: c, label: 'Verification code'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final input = find.byType(EditableText);
      expect(input, findsOneWidget);
      await tester.enterText(input, '１２-٣٤');
      await tester.pump();
      expect(c.value, '1234');
      expect(commits, ['1234']);
      await tester.enterText(input, 'bad');
      await tester.pump();
      expect(tester.widget<EditableText>(input).controller.text, '1234');
      c.clear();
      await tester.pump();
      expect(tester.widget<EditableText>(input).controller.text, isEmpty);
    },
  );
}
