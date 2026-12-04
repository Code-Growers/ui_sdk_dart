import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('an authored waterfall roves focus across rows and cells', (
    tester,
  ) async {
    final spans = [
      WaterfallSpan(
        'req',
        'Request',
        0,
        100,
        children: [WaterfallSpan('db', 'Query', 10, 40)],
      ),
      WaterfallSpan('log', 'Log', 100, 100),
    ];
    final nodes = <String, FocusNode>{};
    addTearDown(() {
      for (final node in nodes.values) {
        node.dispose();
      }
    });
    FocusNode node(String id) => nodes.putIfAbsent(id, FocusNode.new);
    late WaterfallApi api;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: SdkPrimitive(
          definition: waterfallPrimitive,
          options: SdkWaterfallOptions.declarative(id: 'trace', items: spans),
          builder: (instance) {
            api = instance.api;
            final parts = instance.parts;
            final root = parts.root.resolve(null);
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
                  for (final row in root.rows)
                    SdkPrimitivePart(
                      key: ValueKey(row.span.value),
                      slot: 'row',
                      properties: {'value': row.span.value},
                      builder: (_) {
                        final view = parts.row.resolve(row.span.value);
                        return Focus(
                          focusNode: node(view.id),
                          onFocusChange: (f) {
                            if (f) parts.row.resolve(row.span.value).focused();
                          },
                          child: Row(
                            children: [
                              SdkPrimitivePart(
                                slot: 'row-header',
                                properties: {'value': row.span.value},
                                builder: (_) {
                                  final cell = parts.rowHeader.resolve(
                                    row.span.value,
                                  );
                                  return Focus(
                                    focusNode: node(cell.id),
                                    onFocusChange: (f) {
                                      if (f) cell.focused();
                                    },
                                    child: Text(
                                      '${row.span.label}${view.expanded == true ? ' open' : ''}',
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
    node('trace-req-0').requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(find.text('Request open'), findsOneWidget);
    expect(find.text('Query'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(node('trace-db-0').hasPrimaryFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(node('trace-db-1').hasPrimaryFocus, isTrue);
    expect(api.controller.column, 1);
  });
}
