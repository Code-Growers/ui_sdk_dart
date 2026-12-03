import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets(
    'a composed input group uses the native editor callbacks, formatters and focus',
    (tester) async {
      final first = TextEditingController(text: 'draft'),
          second = TextEditingController(text: 'next');
      final node = FocusNode();
      addTearDown(first.dispose);
      addTearDown(second.dispose);
      addTearDown(node.dispose);
      final changes = <String>[];
      bool veto = true;
      Widget view(
        TextEditingController controller, {
        bool disabled = false,
        bool readOnly = false,
      }) => Directionality(
        textDirection: TextDirection.ltr,
        child: SdkFieldSet(
          legend: 'Notes',
          disabled: disabled,
          children: [
            SdkInputGroup.wrap(
              Padding(
                padding: const EdgeInsets.all(4),
                child: EditableText(
                  controller: controller,
                  focusNode: node,
                  readOnly: readOnly,
                  style: const TextStyle(),
                  cursorColor: const Color(0xff000000),
                  backgroundCursorColor: const Color(0xffaaaaaa),
                  inputFormatters: [
                    TextInputFormatter.withFunction(
                      (old, next) => veto && next.text.isEmpty ? old : next,
                    ),
                  ],
                  onChanged: changes.add,
                ),
              ),
              controller: controller,
              focusNode: node,
              readOnly: readOnly,
            ),
          ],
        ),
      );
      await tester.pumpWidget(view(first));
      await tester.tap(find.text('Clear'));
      await tester.pump();
      expect(first.text, 'draft');
      expect(node.hasPrimaryFocus, true);
      expect(changes, isEmpty);
      veto = false;
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(first.text, isEmpty);
      expect(changes, ['']);
      expect(find.text('Clear'), findsNothing);
      await tester.pumpWidget(view(second));
      expect(find.text('Clear'), findsOneWidget);
      first.text = 'detached';
      second.clear();
      await tester.pump();
      expect(find.text('Clear'), findsNothing);
      second.text = 'restored';
      await tester.pumpWidget(view(second, readOnly: true));
      expect(find.text('Clear'), findsNothing);
      await tester.pumpWidget(view(second, disabled: true));
      expect(find.text('Clear'), findsNothing);
      expect(node.canRequestFocus, false);
      await tester.pumpWidget(view(second));
      await tester.tap(find.text('Clear'));
      await tester.pump();
      expect(changes, ['', '']);
      expect(first.text, 'detached');
      expect(second.text, isEmpty);
      expect(node.hasPrimaryFocus, true);
    },
  );

  for (final controlled in [false, true]) {
    testWidgets(
      'an IME keeps its rejected draft until commit (controlled=$controlled)',
      (tester) async {
        final requests = <(String, bool)>[];
        late final InputController c;
        c = InputController(
          initial: 'ad',
          controlled: controlled,
          onChange: (event) {
            requests.add((event.value, event.composing));
            if (event.value.contains('1')) {
              event.cancel();
            } else if (controlled) {
              c.syncValue(event.value);
            }
          },
        );
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: SdkInput(controller: c, label: 'Name'),
          ),
        );
        final field = find.byType(EditableText);
        await tester.showKeyboard(field);
        final editor = tester.widget<EditableText>(field).controller;
        const draft = TextEditingValue(
          text: 'ax1d',
          composing: TextRange(start: 1, end: 3),
          selection: TextSelection.collapsed(offset: 3),
        );
        tester.testTextInput.updateEditingValue(draft);
        await tester.pump();
        expect(c.value, 'ad');
        expect(editor.value, draft);
        tester.testTextInput.updateEditingValue(
          draft.copyWith(composing: TextRange.empty),
        );
        await tester.pump();
        expect(editor.text, 'ad');
        expect(editor.selection.baseOffset, 1);
        expect(requests, [('ax1d', true), ('ax1d', false)]);
        await tester.enterText(field, 'ada');
        expect(c.value, 'ada');
      },
    );
  }

  testWidgets(
    'text and textarea placeholders follow edits, owner updates and privacy',
    (tester) async {
      final registry = ObservationRegistry(), controller = InputController();
      Future<void> mount({
        bool multiline = false,
        bool secret = false,
        String? hint,
      }) => tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SdkObservationScope(
            registry: registry,
            child: Align(
              child: SdkInput(
                label: 'Notes',
                controller: controller,
                multiline: multiline,
                secret: secret,
                placeholder: hint,
              ),
            ),
          ),
        ),
      );
      for (final multiline in [false, true]) {
        await mount(multiline: multiline, hint: 'Write here');
        expect(find.text('Write here'), findsOneWidget);
        expect(registry.snapshot().single.placeholder, 'Write here');
        await tester.enterText(find.byType(EditableText), 'Draft');
        await tester.pump();
        expect(find.text('Write here'), findsNothing);
        expect(registry.snapshot().single.placeholder, isNull);
        controller.clear();
        await tester.pump();
        expect(find.text('Write here'), findsOneWidget);
        await mount(multiline: multiline, secret: true, hint: 'Private prompt');
        expect(find.text('Private prompt'), findsOneWidget);
        expect(registry.snapshot().single.placeholder, isNull);
        expect(registry.snapshot().single.actions, isEmpty);
      }
    },
  );

  testWidgets(
    'an input validates, saves, resets and inherits fieldset disabling',
    (tester) async {
      final c = InputController();
      final f = GlobalKey<FormState>();
      String? saved;
      Widget view(bool disabled) => Directionality(
        textDirection: TextDirection.ltr,
        child: Form(
          key: f,
          child: SdkFieldSet(
            legend: 'Details',
            disabled: disabled,
            children: [
              SdkInput(
                label: 'Title',
                controller: c,
                required: true,
                onSaved: (value) => saved = value,
              ),
            ],
          ),
        ),
      );
      await tester.pumpWidget(view(false));
      expect(f.currentState!.validate(), false);
      await tester.pump();
      expect(find.text('This field is required.'), findsOneWidget);
      c.setValue('Report');
      expect(f.currentState!.validate(), true);
      f.currentState!.save();
      expect(saved, 'Report');
      f.currentState!.reset();
      expect(c.value, isEmpty);
      await tester.pumpWidget(view(true));
      expect(
        tester.widget<EditableText>(find.byType(EditableText)).readOnly,
        true,
      );
      expect(f.currentState!.validate(), true);
    },
  );

  testWidgets(
    'Escape clears and preserves focus, disabled field set prevents editing',
    (tester) async {
      final c = InputController(initial: 'query');
      Widget view(bool disabled) => Directionality(
        textDirection: TextDirection.ltr,
        child: SdkFieldSet(
          legend: 'Search',
          disabled: disabled,
          children: [SdkInputGroup(label: 'Query', controller: c)],
        ),
      );
      await tester.pumpWidget(view(false));
      await tester.tap(find.byType(EditableText));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(c.value, isEmpty);
      expect(
        tester
            .widget<EditableText>(find.byType(EditableText))
            .focusNode
            .hasFocus,
        true,
      );
      c.setValue('again');
      await tester.pumpWidget(view(true));
      expect(find.text('Clear'), findsNothing);
      expect(
        tester.widget<EditableText>(find.byType(EditableText)).readOnly,
        true,
      );
    },
  );
}
