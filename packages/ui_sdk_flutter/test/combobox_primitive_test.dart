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
  const items = [SelectOption('ada', 'Ada'), SelectOption('alan', 'Alan')];

  testWidgets('an authored combobox filters and chooses', (tester) async {
    late ComboboxApi api;
    await tester.pumpWidget(
      _app(
        SdkPrimitive(
          definition: comboboxPrimitive,
          options: const SdkComboboxOptions.declarative(
            id: 'who',
            items: items,
          ),
          builder: (instance) {
            api = instance.api;
            return const SdkComboboxPart();
          },
        ),
      ),
    );
    await tester.enterText(find.byType(EditableText), 'al');
    await tester.pumpAndSettle();
    expect(api.controller.isOpen, isTrue);
    await tester.tap(find.text('Alan'));
    await tester.pumpAndSettle();
    expect(api.controller.selected, ['alan']);
  });

  testWidgets('an authored autocomplete completes its text', (tester) async {
    late AutocompleteApi api;
    await tester.pumpWidget(
      _app(
        SdkPrimitive(
          definition: autocompletePrimitive,
          options: const SdkAutocompleteOptions.declarative(
            id: 'q',
            items: items,
          ),
          builder: (instance) {
            api = instance.api;
            return const SdkAutocompletePart();
          },
        ),
      ),
    );
    await tester.enterText(find.byType(EditableText), 'ad');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ada'));
    await tester.pumpAndSettle();
    expect(api.controller.query, 'Ada');
  });
}
