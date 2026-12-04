import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

DateTime _day(int y, int m, int d) => DateTime.utc(y, m, d);

final _keys = {
  LogicalKeyboardKey.arrowLeft: CalendarKey.left,
  LogicalKeyboardKey.arrowRight: CalendarKey.right,
  LogicalKeyboardKey.arrowUp: CalendarKey.up,
  LogicalKeyboardKey.arrowDown: CalendarKey.down,
  LogicalKeyboardKey.pageUp: CalendarKey.pageUp,
  LogicalKeyboardKey.pageDown: CalendarKey.pageDown,
};

/// A calendar built entirely from authored parts.
class _Calendar extends StatelessWidget {
  const _Calendar(this.options, this.nodes);
  final SdkCalendarOptions options;
  final Map<String, FocusNode> nodes;

  @override
  Widget build(BuildContext context) => SdkPrimitive(
    definition: calendarPrimitive,
    options: options,
    builder: (instance) {
      final parts = instance.parts;
      final grid = parts.grid.resolve(0);
      Widget day(DateTime date) => SdkPrimitivePart(
        slot: 'day',
        properties: {'value': isoDay(date)},
        builder: (_) {
          final view = parts.day.resolve(CalendarDayProps(date));
          if (!view.visible) return const SizedBox(width: 30, height: 20);
          return Focus(
            skipTraversal: !view.tabStop,
            onFocusChange: (focused) {
              if (focused) view.didFocus();
            },
            onKeyEvent: (_, event) {
              if (event is KeyUpEvent) return KeyEventResult.ignored;
              if (event.logicalKey == LogicalKeyboardKey.enter) {
                view.press();
                return KeyEventResult.handled;
              }
              final key = _keys[event.logicalKey];
              if (key == null) return KeyEventResult.ignored;
              view.navigate(key);
              return KeyEventResult.handled;
            },
            child: Builder(
              builder: (context) {
                if (!view.outside) nodes[isoDay(date)] = Focus.of(context);
                return GestureDetector(
                  onTap: view.press,
                  child: SizedBox(
                    width: 30,
                    height: 20,
                    child: Text(
                      '${view.text}${view.selected ? '*' : ''}',
                      key: view.outside
                          ? null
                          : ValueKey('day-${isoDay(date)}'),
                    ),
                  ),
                );
              },
            ),
          );
        },
      );
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(parts.heading.resolve(null).text),
          GestureDetector(
            onTap: parts.next.resolve(null).press,
            child: Text(parts.next.resolve(null).label),
          ),
          for (final week in grid.weeks)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [for (final date in week) day(date)],
            ),
        ],
      );
    },
  );
}

Widget _app(Widget child, {Locale? locale}) => WidgetsApp(
  color: const Color(0xffffffff),
  locale: locale,
  supportedLocales: [?locale, const Locale('en', 'US')],
  onGenerateRoute: (_) =>
      PageRouteBuilder<void>(pageBuilder: (_, _, _) => Center(child: child)),
);

void main() {
  testWidgets('authored calendar parts select and move focus across months', (
    tester,
  ) async {
    final controller = CalendarController(
      today: _day(2026, 3, 10),
      initial: [_day(2026, 3, 30)],
      weekStartsOn: 1,
      locale: 'en-US',
    );
    final nodes = <String, FocusNode>{};
    await tester.pumpWidget(
      _app(_Calendar(SdkCalendarOptions(controller: controller), nodes)),
    );
    expect(find.text('March 2026'), findsOneWidget);
    nodes['2026-03-30']!.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(find.text('April 2026'), findsOneWidget);
    expect(nodes['2026-04-06']!.hasPrimaryFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(controller.value, [_day(2026, 4, 6)]);
    expect(find.text('6*'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
    await tester.pumpAndSettle();
    expect(nodes['2026-03-06']!.hasPrimaryFocus, isTrue);
    await tester.tap(find.byKey(const ValueKey('day-2026-03-12')));
    await tester.pumpAndSettle();
    expect(controller.value, [_day(2026, 3, 12)]);
    expect(nodes['2026-03-12']!.hasPrimaryFocus, isTrue);

    // Focusing another day moves the calendar's focus to it.
    nodes['2026-03-20']!.requestFocus();
    await tester.pump();
    expect(controller.focused, _day(2026, 3, 20));
  });

  testWidgets('a declarative calendar follows the app locale', (tester) async {
    await tester.pumpWidget(
      _app(
        _Calendar(
          SdkCalendarOptions.declarative(
            today: _day(2026, 3, 10),
            defaultMonth: _day(2026, 3, 1),
          ),
          {},
        ),
        locale: const Locale('de', 'DE'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('März 2026'), findsOneWidget);
  });
}
