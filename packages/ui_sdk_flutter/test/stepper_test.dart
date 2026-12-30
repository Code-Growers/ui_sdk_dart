import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets(
    'arrows move focus through unreachable steps and activation follows linear rules',
    (tester) async {
      final c = StepperController(
        items: const [
          StepperItem('a', 'Address'),
          StepperItem('b', 'Billing'),
          StepperItem('c', 'Confirm'),
        ],
      );
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SdkStepper(
            controller: c,
            label: 'Checkout',
            panelBuilder: (item) => Text('Panel ${item.value}'),
          ),
        ),
      );
      await tester.tap(find.text('Address'));
      await tester.pumpAndSettle();
      for (final value in ['b', 'c']) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pumpAndSettle();
        expect(c.tabStop, value);
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(c.current, 'a');
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('Panel b'), findsOneWidget);
      expect(find.text('Panel a'), findsNothing);
    },
  );

  testWidgets(
    'a field whose panel leaves with its step hands focus to the new current step',
    (tester) async {
      final c = StepperController(
        items: const [
          StepperItem('email', 'Email'),
          StepperItem('city', 'City'),
          StepperItem('done', 'Done'),
        ],
      );
      final fields = {
        for (final item in c.items) item.value: FocusNode(),
        'outside': FocusNode(),
      };
      addTearDown(() {
        for (final node in fields.values) {
          node.dispose();
        }
      });
      Widget field(String value) => Focus(
        focusNode: fields[value],
        child: const SizedBox(width: 10, height: 10),
      );
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Column(
            children: [
              field('outside'),
              SdkStepper(
                controller: c,
                label: 'Sign up',
                panelBuilder: (item) => field(item.value),
              ),
            ],
          ),
        ),
      );
      bool onStep(String title) =>
          Focus.of(tester.element(find.text(title))).hasPrimaryFocus;

      fields['email']!.requestFocus();
      await tester.pumpAndSettle();
      c.next();
      await tester.pumpAndSettle();
      expect(onStep('City'), isTrue);

      // Focus outside the panel stays there.
      fields['outside']!.requestFocus();
      await tester.pumpAndSettle();
      c.previous();
      await tester.pumpAndSettle();
      expect(fields['outside']!.hasPrimaryFocus, isTrue);

      // So does focus that the next panel takes.
      c.next();
      await tester.pumpAndSettle();
      fields['city']!.requestFocus();
      await tester.pumpAndSettle();
      c.next();
      fields['done']!.requestFocus();
      await tester.pumpAndSettle();
      expect(fields['done']!.hasPrimaryFocus, isTrue);
    },
  );

  group('a submitted field hands focus to the current step', () {
    final nodes = {
      for (final name in ['outside', 'email', 'city', 'done'])
        name: FocusNode(),
    };
    final text = TextEditingController();
    tearDownAll(() {
      for (final node in nodes.values) {
        node.dispose();
      }
      text.dispose();
    });
    Widget input(String name, {bool autofocus = false, VoidCallback? submit}) =>
        EditableText(
          key: ValueKey('field-$name'),
          controller: text,
          focusNode: nodes[name]!,
          autofocus: autofocus,
          onEditingComplete: submit,
          style: const TextStyle(),
          cursorColor: const Color(0xff000000),
          backgroundCursorColor: const Color(0xff000000),
        );
    StepperController steps() => StepperController(
      items: const [
        StepperItem('email', 'Email'),
        StepperItem('city', 'City'),
        StepperItem('done', 'Done'),
      ],
    );
    Widget app(
      StepperController c, {
      bool shown = true,
      bool autofocus = false,
      bool scoped = false,
    }) => WidgetsApp(
      color: const Color(0xff000000),
      builder: (_, _) => Column(
        children: [
          input('outside'),
          if (shown)
            SdkStepper(
              controller: c,
              label: 'Sign up',
              panelBuilder: (item) {
                final field = input(
                  item.value,
                  autofocus: autofocus && item.value == 'city',
                  submit: c.next,
                );
                return scoped ? FocusScope(child: field) : field;
              },
            ),
        ],
      ),
    );
    Finder field(String value) => find.byKey(ValueKey('field-$value'));
    bool onStep(WidgetTester tester, String title) =>
        Focus.of(tester.element(find.text(title))).hasPrimaryFocus;
    Future<void> submit(WidgetTester tester, String value) async {
      await tester.showKeyboard(field(value));
      await tester.pumpAndSettle();
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
    }

    for (final scoped in [false, true]) {
      testWidgets('on every step (scoped=$scoped)', (tester) async {
        final c = steps();
        await tester.pumpWidget(app(c, scoped: scoped));
        await submit(tester, 'email');
        expect(onStep(tester, 'City'), isTrue);
        await submit(tester, 'city');
        expect(onStep(tester, 'Done'), isTrue);
        expect(c.tabStop, 'done');
      });
    }

    testWidgets('after a step or a field outside had it', (tester) async {
      for (final outside in [false, true]) {
        final c = steps();
        await tester.pumpWidget(app(c));
        if (outside) {
          await tester.showKeyboard(field('outside'));
        } else {
          await tester.tap(find.text('Email'));
        }
        await tester.pumpAndSettle();
        await submit(tester, 'email');
        expect(onStep(tester, 'City'), isTrue);
        expect(c.tabStop, 'city');
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('unless the next panel takes it', (tester) async {
      await tester.pumpWidget(app(steps(), autofocus: true));
      await tester.tap(find.text('Email'));
      await tester.pumpAndSettle();
      await submit(tester, 'email');
      expect(nodes['city']!.hasPrimaryFocus, isTrue);
    });

    testWidgets('and not when the whole stepper leaves', (tester) async {
      final c = steps();
      await tester.pumpWidget(app(c));
      await tester.showKeyboard(field('outside'));
      await tester.pumpAndSettle();
      await tester.showKeyboard(field('email'));
      await tester.pumpAndSettle();
      expect(nodes['email']!.hasPrimaryFocus, isTrue);
      await tester.pumpWidget(app(c, shown: false));
      await tester.pumpAndSettle();
      expect(nodes['outside']!.hasPrimaryFocus, isTrue);
    });
  });
}
