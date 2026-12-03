import 'dart:async';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets(
    'an input method can replace a previous code with partial full-width digits',
    (tester) async {
      final changes = <String>[];
      final c = OtpController(
        initial: '654321',
        onChange: (change) => changes.add(change.value),
      );
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          builder: (_, _) => Center(
            child: SdkOtpInput(controller: c, label: 'Code'),
          ),
        ),
      );
      final finder = find.byType(EditableText);
      await tester.showKeyboard(finder);
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: '１２３',
          composing: TextRange(start: 0, end: 3),
          selection: TextSelection.collapsed(offset: 3),
        ),
      );
      await tester.pump();
      expect(changes, isEmpty);
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: '１２３',
          selection: TextSelection.collapsed(offset: 3),
        ),
      );
      await tester.pump();
      expect(tester.widget<EditableText>(finder).controller.text, '123');
      expect(changes, ['123']);
    },
  );

  testWidgets(
    'a controlled OTP keeps its native draft for an asynchronous owner',
    (tester) async {
      late final OtpController c;
      var echo = true;
      c = OtpController(
        initial: '12345',
        controlled: true,
        onChange: (change) {
          if (echo) scheduleMicrotask(() => c.syncValue(change.value));
        },
      );
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          builder: (_, _) => Center(
            child: SdkOtpInput(controller: c, label: 'Code'),
          ),
        ),
      );
      final finder = find.byType(EditableText);
      await tester.showKeyboard(finder);
      c.pressSlot(1);
      final editor = tester.widget<EditableText>(finder).controller;
      editor.value = const TextEditingValue(
        text: '18345',
        selection: TextSelection.collapsed(offset: 2),
      );
      expect(c.value, '12345');
      expect(editor.text, '18345');
      expect(
        editor.selection,
        const TextSelection(baseOffset: 2, extentOffset: 3),
      );
      await tester.pump();
      expect(c.value, '18345');
      echo = false;
      editor.value = const TextEditingValue(
        text: '18945',
        selection: TextSelection.collapsed(offset: 3),
      );
      expect(editor.text, '18945');
      await tester.pump();
      expect(editor.text, '18345');
      expect(
        editor.selection,
        const TextSelection(baseOffset: 2, extentOffset: 3),
      );
    },
  );

  testWidgets(
    'typing after deleting a middle OTP digit inserts before its neighbor',
    (tester) async {
      final c = OtpController(initial: '123456');
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          builder: (_, _) => Center(
            child: SdkOtpInput(controller: c, label: 'Code'),
          ),
        ),
      );
      await tester.showKeyboard(find.byType(EditableText));
      c.pressSlot(2);
      await tester.pump();
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: '12456',
          selection: TextSelection.collapsed(offset: 2),
        ),
      );
      await tester.pump();
      expect(c.selection, (start: 2, end: 2));
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: '129456',
          selection: TextSelection.collapsed(offset: 3),
        ),
      );
      await tester.pump();
      expect(c.value, '129456');
      expect(c.selection, (start: 3, end: 4));
    },
  );
  testWidgets(
    'OTP form validation, save and reset follow the committed code and fieldset',
    (tester) async {
      final form = GlobalKey<FormState>();
      final reasons = <OtpReason?>[], saved = <String?>[];
      var vetoReset = false;
      final c = OtpController(
        length: 4,
        initial: '12',
        onChange: (event) {
          reasons.add(event.reason);
          if (vetoReset && event.reason == OtpReason.reset) event.cancel();
        },
      );
      Widget scene({bool required = true, bool disabled = false}) => WidgetsApp(
        color: const Color(0xffffffff),
        builder: (_, _) => Form(
          key: form,
          child: SdkFieldSet(
            disabled: disabled,
            legend: 'Verify',
            children: [
              SdkOtpInput(
                label: 'Code',
                controller: c,
                required: required,
                onSaved: saved.add,
                requiredMessage: 'Missing code',
                incompleteMessage: 'Finish the code',
              ),
            ],
          ),
        ),
      );
      await tester.pumpWidget(scene());
      expect(form.currentState!.validate(), false);
      await tester.pump();
      expect(find.text('Finish the code'), findsOneWidget);
      c.clear();
      expect(form.currentState!.validate(), false);
      await tester.pump();
      expect(find.text('Missing code'), findsOneWidget);
      await tester.pumpWidget(scene(required: false));
      expect(form.currentState!.validate(), true);
      await tester.enterText(find.byType(EditableText), '1234');
      expect(form.currentState!.validate(), true);
      form.currentState!.save();
      expect(saved, ['1234']);
      vetoReset = true;
      form.currentState!.reset();
      expect(c.value, '1234');
      vetoReset = false;
      form.currentState!.reset();
      await tester.pump();
      expect(c.value, '12');
      expect(reasons.last, OtpReason.reset);
      expect(
        tester.widget<EditableText>(find.byType(EditableText)).controller.text,
        '12',
      );
      await tester.pumpWidget(scene(disabled: true));
      expect(form.currentState!.validate(), true);
      form.currentState!.save();
      expect(saved, ['1234']);
      expect(
        tester
            .widget<EditableText>(find.byType(EditableText))
            .focusNode
            .canRequestFocus,
        false,
      );
    },
  );

  for (final kind in [
    PointerDeviceKind.touch,
    PointerDeviceKind.stylus,
    PointerDeviceKind.mouse,
  ]) {
    testWidgets(
      'a $kind tap selects the painted RTL slot on the first and later presses',
      (tester) async {
        final c = OtpController(initial: '1234', length: 4);
        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xffffffff),
            builder: (_, _) => Directionality(
              textDirection: TextDirection.rtl,
              child: Center(
                child: SdkOtpInput(
                  controller: c,
                  label: 'Code',
                  groupStarts: const [1, 3],
                  separatorBuilder: (_, i) => Text('break $i'),
                  slotBuilder: (_, i, slot) => SizedBox(
                    key: ValueKey(i),
                    width: 28 + i * 8.0,
                    height: 40,
                    child: Text(slot.character ?? ''),
                  ),
                ),
              ),
            ),
          ),
        );
        final editable = tester.widget<EditableText>(find.byType(EditableText));
        expect(find.text('break 1'), findsOneWidget);
        expect(find.text('break 3'), findsOneWidget);
        for (final i in [1, 3, 0]) {
          await tester.tapAt(
            tester.getCenter(find.byKey(ValueKey(i))),
            kind: kind,
          );
          await tester.pump();
          expect(editable.focusNode.hasPrimaryFocus, true);
          expect(c.selection, (start: i, end: i + 1));
          expect(
            editable.controller.selection,
            TextSelection(baseOffset: i, extentOffset: i + 1),
          );
        }
        tester.testTextInput.updateEditingValue(
          const TextEditingValue(
            text: '9234',
            selection: TextSelection.collapsed(offset: 1),
          ),
        );
        await tester.pump();
        expect(c.value, '9234');
      },
    );
  }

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
