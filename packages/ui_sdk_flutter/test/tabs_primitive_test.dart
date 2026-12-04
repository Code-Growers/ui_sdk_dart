import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

final _keys = {
  LogicalKeyboardKey.arrowLeft: 'ArrowLeft',
  LogicalKeyboardKey.arrowRight: 'ArrowRight',
  LogicalKeyboardKey.home: 'Home',
  LogicalKeyboardKey.end: 'End',
};

/// An authored tab wired through its typed slot.
class _Tab extends StatelessWidget {
  const _Tab(this.value, this.nodes, {super.key});
  final String value;
  final Map<String, FocusNode> nodes;
  @override
  Widget build(BuildContext context) {
    final parts = tabsPrimitive.of(context).parts;
    return SdkPrimitivePart(
      slot: 'tab',
      properties: {'value': value, 'disabled': value == 'off'},
      builder: (_) {
        final view = parts.tab.resolve(value);
        return Focus(
          skipTraversal: !view.tabStop,
          onFocusChange: (focused) {
            if (focused) view.didFocus();
          },
          onKeyEvent: (_, event) {
            final key = _keys[event.logicalKey];
            if (event is KeyUpEvent || key == null) {
              return KeyEventResult.ignored;
            }
            return view.navigate(key)
                ? KeyEventResult.handled
                : KeyEventResult.ignored;
          },
          child: Builder(
            builder: (context) {
              nodes[value] = Focus.of(context);
              return GestureDetector(
                // A tab takes focus when pressed, as a button does.
                onTap: () {
                  Focus.of(context).requestFocus();
                  view.press();
                },
                child: Text('$value ${view.selected ? 'on' : 'off'}'),
              );
            },
          ),
        );
      },
    );
  }
}

void main() {
  testWidgets('authored tabs rove in tree order and show their panel', (
    tester,
  ) async {
    final values = <String?>[];
    final order = ValueNotifier(['a', 'b', 'off', 'c']);
    final nodes = <String, FocusNode>{};
    late TabsApi api;
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => SdkPrimitive(
            definition: tabsPrimitive,
            options: SdkTabsOptions.declarative(
              onValueChange: (change) => values.add(change.value),
            ),
            builder: (instance) {
              api = instance.api;
              return ValueListenableBuilder<List<String>>(
                valueListenable: order,
                builder: (_, tabs, _) => Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final value in tabs)
                      _Tab(value, nodes, key: ValueKey(value)),
                    for (final value in tabs)
                      if (instance.parts.panel
                          .resolve(TabPanelProps(value))
                          .present)
                        Text('panel $value'),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('a on'), findsOneWidget);
    expect(find.text('panel a'), findsOneWidget);

    nodes['a']!.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(nodes['b']!.hasPrimaryFocus, isTrue);
    expect(find.text('panel b'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(nodes['off']!.hasPrimaryFocus, isTrue);
    expect(values, ['b'], reason: 'A disabled tab is focused, not selected.');

    // Rendered order, not mounting order, decides navigation.
    order.value = ['c', 'off', 'b', 'a'];
    await tester.pump();
    await tester.pump();
    nodes['b']!.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(nodes['a']!.hasPrimaryFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    await tester.pump();
    expect(nodes['c']!.hasPrimaryFocus, isTrue);
    expect(values, ['b', 'a', 'c']);

    await tester.tap(find.text('b off'));
    await tester.pump();
    expect(find.text('panel b'), findsOneWidget);
    expect(nodes['b']!.hasPrimaryFocus, isTrue);
    nodes['b']!.unfocus();
    await tester.pump();
    api.focus();
    await tester.pump();
    expect(nodes['b']!.hasPrimaryFocus, isTrue);
  });
}
