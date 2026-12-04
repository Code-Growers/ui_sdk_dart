import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('an authored listbox roves focus and selects', (tester) async {
    final nodes = {
      for (final v in ['a', 'b', 'c']) v: FocusNode(),
    };
    late ListboxApi api;
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => SdkPrimitive(
            definition: listboxPrimitive,
            options: const SdkListboxOptions.declarative(defaultValue: ['b']),
            builder: (instance) {
              api = instance.api;
              final parts = instance.parts;
              Widget item(String value) {
                final props = ListboxItemProps(value, label: value);
                return SdkPrimitivePart(
                  slot: 'item',
                  properties: {'value': value, 'label': value},
                  builder: (_) {
                    final view = parts.item.resolve(props);
                    return Focus(
                      focusNode: nodes[value],
                      onFocusChange: (focused) {
                        if (focused) parts.item.resolve(props).focused();
                      },
                      child: GestureDetector(
                        onTap: () => parts.item.resolve(props).press(),
                        child: Text('$value${view.selected ? ' *' : ''}'),
                      ),
                    );
                  },
                );
              }

              return Focus(
                canRequestFocus: false,
                onKeyEvent: (_, event) {
                  if (event is KeyUpEvent) return KeyEventResult.ignored;
                  final key = {
                    LogicalKeyboardKey.arrowDown: 'ArrowDown',
                    LogicalKeyboardKey.arrowUp: 'ArrowUp',
                  }[event.logicalKey];
                  return key != null && parts.root.resolve(null).key(key)
                      ? KeyEventResult.handled
                      : KeyEventResult.ignored;
                },
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [item('a'), item('b'), item('c')],
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('b *'), findsOneWidget);
    nodes['b']!.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(nodes['c']!.hasPrimaryFocus, isTrue);
    expect(api.controller.value, ['c']);
    await tester.tap(find.text('a'));
    await tester.pump();
    expect(find.text('a *'), findsOneWidget);
  });
}
