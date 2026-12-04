import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('an authored tree roves focus, expands and selects', (
    tester,
  ) async {
    final nodes = <String, FocusNode>{};
    addTearDown(() {
      for (final node in nodes.values) {
        node.dispose();
      }
    });
    late TreeApi api;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: SdkPrimitive(
          definition: treePrimitive,
          options: SdkTreeOptions.declarative(
            id: 'files',
            items: treeFromPaths(['src/a.dart', 'README.md']),
          ),
          builder: (instance) {
            api = instance.api;
            final parts = instance.parts;
            Widget item(TreeItem node) => SdkPrimitivePart(
              key: ValueKey(node.value),
              slot: 'item',
              properties: {'value': node.value},
              builder: (_) {
                final view = parts.item.resolve(node.value);
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Focus(
                      focusNode: nodes.putIfAbsent(node.value, FocusNode.new),
                      onFocusChange: (f) {
                        if (f) parts.item.resolve(node.value).focused();
                      },
                      child: GestureDetector(
                        onTap: () => parts.item.resolve(node.value).press(),
                        child: Text(
                          '${node.label}${view.selected == true ? ' *' : ''}',
                        ),
                      ),
                    ),
                    if (view.expanded == true)
                      for (final child in node.children!) item(child),
                  ],
                );
              },
            );
            return Focus(
              canRequestFocus: false,
              onKeyEvent: (_, event) {
                if (event is KeyUpEvent) return KeyEventResult.ignored;
                final key = {
                  LogicalKeyboardKey.arrowDown: 'ArrowDown',
                  LogicalKeyboardKey.arrowRight: 'ArrowRight',
                }[event.logicalKey];
                return key != null && parts.root.resolve(null).key(key)
                    ? KeyEventResult.handled
                    : KeyEventResult.ignored;
              },
              child: Column(
                children: [
                  for (final node in parts.root.resolve(null).items) item(node),
                ],
              ),
            );
          },
        ),
      ),
    );
    nodes['src']!.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(find.text('a.dart'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(nodes['src/a.dart']!.hasPrimaryFocus, isTrue);
    await tester.tap(find.text('README.md'));
    await tester.pump();
    expect(find.text('README.md *'), findsOneWidget);
    expect(api.controller.selected, ['README.md']);
  });
}
