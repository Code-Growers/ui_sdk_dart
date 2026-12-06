import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets(
    'a custom Flutter editor keeps its selection with the trigger menu',
    (tester) async {
      final text = TextEditingController();
      final focus = FocusNode();
      late void Function(EditorChange) notify;
      final model = TriggerMenuController.withEditor(
        TextEditorAdapter(
          text: () => text.text,
          selection: () => text.selection.isValid
              ? (start: text.selection.start, end: text.selection.end)
              : null,
          replace: (start, end, part, _) {
            text.value = TextEditingValue(
              text: text.text.replaceRange(start, end, part.label),
              selection: TextSelection.collapsed(offset: start + part.length),
            );
            return true;
          },
          subscribe: (listener) {
            notify = listener;
            return () {};
          },
        ),
        const [
          TriggerDefinition('@', items: [SelectOption('ada', 'Ada')]),
        ],
      );
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          builder: (_, __) => Center(
            child: SdkTriggerMenu(
              label: 'Message',
              controller: model,
              editorBuilder: (_) => EditableText(
                controller: text,
                focusNode: focus,
                style: const TextStyle(color: Color(0xff000000)),
                cursorColor: const Color(0xff000000),
                backgroundCursorColor: const Color(0xffffffff),
                onChanged: (_) => notify(EditorChange.userInput),
              ),
            ),
          ),
        ),
      );
      await tester.enterText(find.byType(EditableText), '@a');
      await tester.pump();
      expect(find.text('Ada'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(text.text, '@Ada ');
      expect(text.selection.baseOffset, 5);
      expect(focus.hasFocus, true);
      await tester.pumpWidget(const SizedBox());
      model.dispose();
      focus.dispose();
      text.dispose();
    },
  );

  testWidgets(
    'suggestions overlay follows the caret inside a route and a press keeps editing',
    (tester) async {
      final c = TriggerMenuController(TokenInputController(), const [
        TriggerDefinition('@', items: [SelectOption('ada', 'Ada')]),
      ], plainText: true);
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff222222),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, __, ___) => Center(
              child: SizedBox(
                width: 300,
                child: SdkTriggerMenu(label: 'Message', controller: c),
              ),
            ),
          ),
        ),
      );
      await tester.enterText(find.byType(EditableText), 'Hi @a');
      await tester.pumpAndSettle();
      final edit = tester.getRect(find.byType(EditableText)),
          suggestion = tester.getRect(find.text('Ada'));
      expect(suggestion.top, greaterThanOrEqualTo(edit.top));
      expect(suggestion.left, greaterThan(edit.left));
      await tester.tap(find.text('Ada'));
      await tester.pumpAndSettle();
      expect(c.editor.label, 'Hi @Ada ');
      expect(c.open, false);
    },
  );
  testWidgets('keyboard selects a suggestion in the focused editor', (
    tester,
  ) async {
    final e = TokenInputController();
    final c = TriggerMenuController(e, const [
      TriggerDefinition(
        '@',
        items: [SelectOption('ada', 'Ada'), SelectOption('grace', 'Grace')],
      ),
    ]);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        builder: (_, __) => Center(
          child: SdkTriggerMenu(label: 'Message', controller: c),
        ),
      ),
    );
    await tester.enterText(find.byType(EditableText), '@');
    await tester.pump();
    expect(find.text('Grace'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(c.active, 'grace');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(e.text, '[@Grace](mention:grace) ');
    await tester.pumpWidget(const SizedBox());
    c.dispose();
  });

  testWidgets(
    "a token editor's Ctrl+Enter submit waits while its trigger menu is open",
    (tester) async {
      final e = TokenInputController();
      final c = TriggerMenuController(e, const [
        TriggerDefinition(
          '@',
          items: [SelectOption('ada', 'Ada'), SelectOption('alan', 'Alan')],
        ),
      ]);
      final submitted = <String>[];
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          builder: (_, __) => Center(
            child: SdkTriggerMenu(
              label: 'Message',
              controller: c,
              editorBuilder: (_) => SdkTokenInput(
                label: 'Message',
                controller: e,
                submitShortcut: 'ctrl+enter',
                onSubmit: () => submitted.add(e.label),
              ),
            ),
          ),
        ),
      );
      await tester.enterText(find.byType(EditableText), 'Hi @a');
      await tester.pump();
      expect(c.open, isTrue);
      Future<void> controlEnter() async {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pump();
      }

      await controlEnter();
      expect(submitted, isEmpty);
      expect(c.open, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(c.open, isFalse);
      await controlEnter();
      expect(submitted, ['Hi @a']);
      await tester.pumpWidget(const SizedBox());
      c.dispose();
    },
  );
}
