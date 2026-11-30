import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('keyboard preview and activation preserve multi selection', (
    tester,
  ) async {
    final c = ListboxController(const [
      SelectOption('a', 'Alpha'),
      SelectOption('b', 'Beta', disabled: true),
      SelectOption('c', 'Charlie'),
    ], multiple: true);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xff222222),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, __, ___) => Center(
            child: SdkListbox(label: 'Letters', controller: c),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Alpha'));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(c.active, 'c');
    expect(c.value, ['a']);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(c.value, ['a', 'c']);
  });
}
