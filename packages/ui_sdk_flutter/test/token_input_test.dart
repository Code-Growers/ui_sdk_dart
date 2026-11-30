import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('inline removal preserves focus and the editor caret', (
    tester,
  ) async {
    final c = TokenInputController(
      initial: const [
        TokenText('Ask '),
        InputToken(type: 'person', value: 'ada', label: 'Ada'),
        TokenText(' now'),
      ],
    );
    final editor = GlobalKey<EditableTextState>();
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        builder: (_, __) => Center(
          child: SdkTokenInput(
            label: 'Message',
            controller: c,
            placeholder: 'Write a message',
            editorKey: editor,
            getTokenDescription: (_) => 'contact',
            removeIcon: const Text('Remove'),
          ),
        ),
      ),
    );
    await tester.showKeyboard(find.byType(EditableText));
    c.select(c.length, c.length);
    await tester.pump();
    await tester.tap(find.text('Remove'));
    await tester.pump();
    expect(c.label, 'Ask  now');
    expect(c.start, c.length);
    expect(editor.currentState!.widget.focusNode.hasFocus, true);
    expect(find.bySemanticsLabel('Removed contact Ada'), findsOneWidget);
    expect(find.text('Write a message'), findsNothing);
    c.replace(0, c.length, const []);
    await tester.pump();
    expect(find.text('Write a message'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a native backspace selects a chip before removing it', (
    tester,
  ) async {
    final c = TokenInputController(
      deletion: TokenDeletion.select,
      initial: [
        const TokenText('Ask '),
        const InputToken(type: 'person', value: 'ada', label: 'Ada'),
      ],
    );
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        builder: (_, __) => Center(
          child: SdkTokenInput(label: 'Message', controller: c),
        ),
      ),
    );
    await tester.showKeyboard(find.byType(EditableText));
    void backspace() => tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'Ask ',
        selection: TextSelection.collapsed(offset: 4),
      ),
    );
    backspace();
    await tester.pump();
    expect(c.label, 'Ask Ada');
    expect((c.start, c.end), (4, 5));
    backspace();
    await tester.pump();
    expect(c.label, 'Ask ');
  });

  testWidgets('native editing keeps an adjacent mention atomic', (
    tester,
  ) async {
    final c = TokenInputController(
      initial: [
        const TokenText('Ask '),
        const InputToken(type: 'person', value: 'ada', label: 'Ada'),
      ],
    );
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        builder: (_, __) => Center(
          child: SdkTokenInput(label: 'Message', controller: c),
        ),
      ),
    );
    expect(find.text('Ada'), findsOneWidget);
    await tester.showKeyboard(find.byType(EditableText));
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'Ask \uFFFC!',
        selection: TextSelection.collapsed(offset: 6),
      ),
    );
    await tester.pump();
    expect(c.text, 'Ask [@Ada](person:ada)!');
    c.select(4, 5);
    c.insert([const TokenText('Grace')]);
    await tester.pump();
    expect(find.text('Ada'), findsNothing);
    expect(c.label, 'Ask Grace!');
  });
}
