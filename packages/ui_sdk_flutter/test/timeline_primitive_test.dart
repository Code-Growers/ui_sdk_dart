import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('authored timeline items rove focus in tree order', (
    tester,
  ) async {
    final nodes = {
      for (final v in ['first', 'second', 'third']) v: FocusNode(),
    };
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => SdkPrimitive(
            definition: timelinePrimitive,
            options: const SdkTimelineOptions(),
            builder: (instance) {
              final parts = instance.parts;
              Widget item(String value, String status) {
                final props = TimelineItemProps(value);
                return SdkPrimitivePart(
                  slot: 'item',
                  properties: {'value': value, 'status': status},
                  builder: (_) {
                    final view = parts.item.resolve(props);
                    return Focus(
                      focusNode: nodes[value],
                      onFocusChange: (focused) {
                        if (focused) parts.item.resolve(props).focused();
                      },
                      onKeyEvent: (_, event) {
                        if (event is KeyUpEvent) return KeyEventResult.ignored;
                        final key = {
                          LogicalKeyboardKey.arrowDown: 'ArrowDown',
                          LogicalKeyboardKey.arrowUp: 'ArrowUp',
                        }[event.logicalKey];
                        return key != null && parts.item.resolve(props).key(key)
                            ? KeyEventResult.handled
                            : KeyEventResult.ignored;
                      },
                      child: Text(
                        '$value ${view.position}/${view.count}'
                        '${view.active ? ' active' : ''}',
                      ),
                    );
                  },
                );
              }

              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  item('first', 'complete'),
                  item('second', 'current'),
                  item('third', 'upcoming'),
                ],
              );
            },
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('second 2/3 active'), findsOneWidget);
    nodes['second']!.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(nodes['third']!.hasPrimaryFocus, isTrue);
    expect(find.text('third 3/3 active'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(nodes['first']!.hasPrimaryFocus, isTrue, reason: 'It loops.');
  });
}
