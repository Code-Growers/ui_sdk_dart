import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('an authored select opens and chooses an item', (tester) async {
    late SelectApi api;
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => Align(
            alignment: Alignment.topLeft,
            child: SdkPrimitive(
              definition: selectPrimitive,
              options: const SdkSelectOptions.declarative(
                id: 'fruit',
                items: [
                  SelectOption('a', 'Apple'),
                  SelectOption('b', 'Banana'),
                ],
                placeholder: 'Pick',
              ),
              builder: (instance) {
                api = instance.api;
                final parts = instance.parts;
                return SdkSelectPart(
                  triggerBuilder: (_, _, _) =>
                      Text(parts.value.resolve(null).text),
                  optionBuilder: (option, _, _) {
                    final item = parts.item.resolve(option.value);
                    return Text('${item.label}${item.selected ? ' *' : ''}');
                  },
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Pick'));
    await tester.pumpAndSettle();
    expect(api.controller.isOpen, isTrue);
    await tester.tap(find.text('Banana'));
    await tester.pumpAndSettle();
    expect(api.controller.selectedValues, ['b']);
    expect(find.text('Banana'), findsOneWidget);
  });
}
