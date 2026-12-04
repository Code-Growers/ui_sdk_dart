import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

final _keys = {
  LogicalKeyboardKey.arrowLeft: 'ArrowLeft',
  LogicalKeyboardKey.arrowRight: 'ArrowRight',
  LogicalKeyboardKey.arrowUp: 'ArrowUp',
  LogicalKeyboardKey.arrowDown: 'ArrowDown',
  LogicalKeyboardKey.home: 'Home',
  LogicalKeyboardKey.end: 'End',
};

/// An authored radio wired through its typed slot.
class _Radio extends StatelessWidget {
  const _Radio(this.value, this.nodes, {super.key, this.disabled = false});
  final String value;
  final bool disabled;
  final Map<String, FocusNode> nodes;
  @override
  Widget build(BuildContext context) {
    final parts = radioGroupPrimitive.of(context).parts;
    return SdkPrimitivePart(
      slot: 'root',
      properties: {'value': value, 'disabled': disabled},
      builder: (_) {
        final view = parts.root.resolve(value);
        return Focus(
          skipTraversal: !view.tabStop,
          onKeyEvent: (_, event) {
            final key = _keys[event.logicalKey];
            if (event is KeyUpEvent || key == null) {
              return KeyEventResult.ignored;
            }
            return view.navigate(
                  key,
                  rtl: Directionality.of(context) == TextDirection.rtl,
                )
                ? KeyEventResult.handled
                : KeyEventResult.ignored;
          },
          child: Builder(
            builder: (context) {
              nodes[value] = Focus.of(context);
              return GestureDetector(
                onTap: view.press,
                child: Text('$value ${view.checked ? 'on' : 'off'}'),
              );
            },
          ),
        );
      },
    );
  }
}

void main() {
  testWidgets(
    'authored radios rove in tree order, select and follow their field set',
    (tester) async {
      final values = <String?>[];
      final order = ValueNotifier(['a', 'b', 'c', 'd']);
      final locked = ValueNotifier(false);
      final nodes = <String, FocusNode>{};
      late RadioGroupApi api;
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => ValueListenableBuilder<bool>(
              valueListenable: locked,
              builder: (_, disabled, _) => SdkFieldSet(
                legend: 'Size',
                disabled: disabled,
                children: [
                  SdkPrimitive(
                    definition: radioGroupPrimitive,
                    options: SdkRadioGroupOptions.declarative(
                      defaultValue: 'b',
                      onValueChange: (change) => values.add(change.value),
                    ),
                    builder: (instance) {
                      api = instance.api;
                      return ValueListenableBuilder<List<String>>(
                        valueListenable: order,
                        builder: (_, keys, _) => Column(
                          children: [
                            for (final key in keys)
                              _Radio(
                                key,
                                nodes,
                                key: ValueKey(key),
                                disabled: key == 'a',
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      expect(find.text('b on'), findsOneWidget);
      api.focus();
      await tester.pump();
      expect(nodes['b']!.hasPrimaryFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(nodes['c']!.hasPrimaryFocus, isTrue);
      expect(find.text('c on'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      // The disabled radio is skipped when the group loops.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(nodes['b']!.hasPrimaryFocus, isTrue);

      // Rendered order, not mounting order, decides navigation.
      order.value = ['c', 'a', 'b', 'd'];
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump();
      expect(nodes['c']!.hasPrimaryFocus, isTrue);
      await tester.tap(find.text('a off'));
      await tester.pump();
      expect(values, ['c', 'd', 'b', 'c']);

      locked.value = true;
      await tester.pump();
      expect(api.disabled, isTrue);
      expect(api.tabStop, isNull);
    },
  );
}
