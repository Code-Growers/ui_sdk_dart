import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

Widget _app(Widget child) => WidgetsApp(
  color: const Color(0xffffffff),
  onGenerateRoute: (_) => PageRouteBuilder<void>(
    pageBuilder: (_, _, _) => Align(alignment: Alignment.topLeft, child: child),
  ),
);

void main() {
  testWidgets('an authored field set disables nested fields and inputs', (
    tester,
  ) async {
    final locked = ValueNotifier(false);
    late FieldApi field;
    late TextInputApi input;
    await tester.pumpWidget(
      _app(
        ValueListenableBuilder<bool>(
          valueListenable: locked,
          builder: (_, disabled, _) => SdkPrimitive(
            definition: fieldSetPrimitive,
            options: SdkFieldSetOptions(id: 'ship', disabled: disabled),
            builder: (_) => SdkPrimitive(
              definition: fieldPrimitive,
              options: const SdkFieldOptions(id: 'street'),
              builder: (instance) {
                field = instance.api;
                return SdkPrimitive(
                  definition: inputPrimitive,
                  options: const SdkInputOptions.declarative(),
                  builder: (instance) {
                    input = instance.api;
                    return const SizedBox(width: 10, height: 10);
                  },
                );
              },
            ),
          ),
        ),
      ),
    );
    expect((field.disabled, input.disabled), (false, false));
    locked.value = true;
    await tester.pump();
    await tester.pump();
    expect((field.disabled, input.disabled), (true, true));
  });

  testWidgets('an authored input group clears and refocuses its input', (
    tester,
  ) async {
    final controller = InputController(initial: 'abc');
    final text = TextEditingController(text: 'abc');
    final node = FocusNode();
    await tester.pumpWidget(
      _app(
        SdkPrimitive(
          definition: inputGroupPrimitive,
          options: SdkInputGroupOptions(controller: controller),
          builder: (instance) {
            final clear = instance.parts.clear.resolve(null);
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SdkPrimitivePart(
                  slot: 'group',
                  builder: (_) => SizedBox(
                    width: 100,
                    child: EditableText(
                      controller: text,
                      focusNode: node,
                      style: const TextStyle(),
                      cursorColor: const Color(0xff000000),
                      backgroundCursorColor: const Color(0xff000000),
                    ),
                  ),
                ),
                if (clear.visible)
                  GestureDetector(
                    onTap: clear.press,
                    child: const Text('Clear'),
                  ),
              ],
            );
          },
        ),
      ),
    );
    await tester.tap(find.text('Clear'));
    await tester.pump();
    expect(controller.value, '');
    expect(node.hasFocus, isTrue);
    expect(find.text('Clear'), findsNothing);
  });
}
