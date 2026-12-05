import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('arrow keys on a text field step through its history', (
    tester,
  ) async {
    final controller = TextEditingController(text: 'dra');
    final history = InputHistory<String>(
      entries: () => ['one', 'hello'],
      read: () => controller.text,
      write: (value, _) {
        controller.text = value;
        return true;
      },
    );
    final focus = FocusNode();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Focus(
          onKeyEvent: (_, event) =>
              inputHistoryKeyEvent(history, event, controller),
          child: EditableText(
            controller: controller,
            focusNode: focus,
            style: const TextStyle(),
            cursorColor: const Color(0xff000000),
            backgroundCursorColor: const Color(0xff888888),
          ),
        ),
      ),
    );
    focus.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    expect(controller.text, 'hello');
    expect(controller.selection, const TextSelection.collapsed(offset: 5));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    expect(controller.text, 'one');
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    expect(controller.text, 'one');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    expect(controller.text, 'dra');
  });

  testWidgets(
    'a multi-line field reaches its history only from the edge lines',
    (tester) async {
      final controller = TextEditingController(text: 'first\nsecond');
      final history = InputHistory<String>(
        entries: () => ['one'],
        read: () => controller.text,
        write: (value, _) {
          controller.text = value;
          return true;
        },
      );
      KeyEventResult press(int caret) {
        controller.selection = TextSelection.collapsed(offset: caret);
        return inputHistoryKeyEvent(
          history,
          const KeyDownEvent(
            physicalKey: PhysicalKeyboardKey.arrowUp,
            logicalKey: LogicalKeyboardKey.arrowUp,
            timeStamp: Duration.zero,
          ),
          controller,
          multiline: true,
        );
      }

      expect(press(9), KeyEventResult.ignored);
      expect(press(2), KeyEventResult.handled);
      expect(controller.text, 'one');
    },
  );
}
