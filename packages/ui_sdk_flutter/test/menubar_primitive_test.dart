import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('an authored menubar opens its menus from its triggers', (
    tester,
  ) async {
    final file = SdkMenuController(const [MenuEntry('new', 'New')]);
    final edit = SdkMenuController(const [MenuEntry('copy', 'Copy')]);
    addTearDown(() {
      file.dispose();
      edit.dispose();
    });
    late MenubarApi api;
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => Align(
            alignment: Alignment.topLeft,
            child: SdkPrimitive(
              definition: menubarPrimitive,
              options: SdkMenubarOptions.declarative(
                id: 'bar',
                entries: [
                  MenubarEntry('file', 'File', file),
                  MenubarEntry('edit', 'Edit', edit),
                ],
              ),
              builder: (instance) {
                api = instance.api;
                return const SdkMenubarPart();
              },
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('File'));
    await tester.pumpAndSettle();
    expect(api.controller.open, 'file');
    expect(find.text('New'), findsOneWidget);
    expect(api.close(), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('New'), findsNothing);
  });
}
