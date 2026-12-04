import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

Widget _app(
  PrimitiveDefinition<SdkDialogOptions, bool, DialogApi, DialogParts>
  definition,
  FocusNode trigger,
  List<Object?> results, {
  bool modal = true,
  FocusNode? closeNode,
}) => WidgetsApp(
  color: const Color(0xffffffff),
  onGenerateRoute: (_) => PageRouteBuilder<void>(
    pageBuilder: (_, _, _) => SdkPrimitive(
      definition: definition,
      options: SdkDialogOptions.declarative(
        id: 'settings',
        modal: modal,
        onOpenChange: (change) {
          if (!change.value) results.add(change.returnValue);
        },
      ),
      builder: (instance) {
        final parts = instance.parts;
        const props = DialogCloseProps(value: 'done');
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SdkPrimitivePart(
              slot: 'trigger',
              properties: const {'id': 'open'},
              builder: (_) => Focus(
                focusNode: trigger,
                child: GestureDetector(
                  onTap: () => parts.trigger
                      .resolve(const DialogTriggerProps(id: 'open'))
                      .press(),
                  child: const Text('Open'),
                ),
              ),
            ),
            SdkDialogPart(
              label: 'Settings',
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SdkPrimitivePart(
                    slot: 'title',
                    builder: (_) => const Text('Settings title'),
                  ),
                  SdkPrimitivePart(
                    slot: 'close',
                    builder: (_) {
                      final close = parts.close.resolve(props);
                      return Focus(
                        focusNode: closeNode,
                        autofocus: close.autofocus,
                        child: Builder(
                          builder: (context) => GestureDetector(
                            onTap: parts.close.resolve(props).press,
                            child: Text(
                              Focus.of(context).hasPrimaryFocus
                                  ? 'Done (focused)'
                                  : 'Done',
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        );
      },
    ),
  ),
);

void main() {
  testWidgets('an authored dialog opens its route, closes and returns focus', (
    tester,
  ) async {
    final trigger = FocusNode();
    final results = <Object?>[];
    await tester.pumpWidget(_app(dialogPrimitive, trigger, results));
    expect(find.text('Settings title'), findsNothing);

    trigger.requestFocus();
    await tester.pump();
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Settings title'), findsOneWidget);
    expect(trigger.hasFocus, isFalse, reason: 'The modal takes focus.');

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Settings title'), findsNothing);
    expect(trigger.hasPrimaryFocus, isTrue);
    expect(results, [null]);

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Settings title'), findsNothing);
    expect(results, [null, 'done']);
  });

  testWidgets('an authored alert dialog focuses its close part', (
    tester,
  ) async {
    await tester.pumpWidget(_app(alertDialogPrimitive, FocusNode(), []));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Done (focused)'), findsOneWidget);
  });

  testWidgets(
    'a non-modal dialog opened by a pointer returns focus to its trigger',
    (tester) async {
      final trigger = FocusNode(), close = FocusNode();
      await tester.pumpWidget(
        _app(dialogPrimitive, trigger, [], modal: false, closeNode: close),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(trigger.hasFocus, isFalse, reason: 'A tap does not focus it.');
      close.requestFocus();
      await tester.pump();
      await tester.tap(find.textContaining('Done'));
      await tester.pumpAndSettle();
      expect(find.text('Settings title'), findsNothing);
      expect(trigger.hasPrimaryFocus, isTrue);
    },
  );
}
