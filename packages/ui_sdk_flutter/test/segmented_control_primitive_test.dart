import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

final _keys = {
  LogicalKeyboardKey.arrowRight: 'ArrowRight',
  LogicalKeyboardKey.arrowDown: 'ArrowDown',
};

/// An authored segment wired through its typed item slot.
class _Segment extends StatelessWidget {
  const _Segment(this.value, this.nodes, {super.key});
  final String value;
  final Map<String, FocusNode> nodes;
  @override
  Widget build(BuildContext context) {
    final parts = segmentedControlPrimitive.of(context).parts;
    return SdkPrimitivePart(
      slot: 'item',
      properties: {'value': value},
      builder: (_) {
        final view = parts.item.resolve(value);
        return Focus(
          skipTraversal: !view.tabStop,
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
              return Text('$value ${view.checked ? 'on' : 'off'}');
            },
          ),
        );
      },
    );
  }
}

void main() {
  testWidgets(
    'authored segments rove in tree order and follow their field set',
    (tester) async {
      final order = ValueNotifier(['list', 'grid', 'board']);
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
                legend: 'View',
                disabled: disabled,
                children: [
                  SdkPrimitive(
                    definition: segmentedControlPrimitive,
                    options: const SdkSegmentedControlOptions.declarative(
                      defaultValue: 'list',
                    ),
                    builder: (instance) {
                      api = instance.api;
                      return ValueListenableBuilder<List<String>>(
                        valueListenable: order,
                        builder: (_, values, _) => Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final value in values)
                              _Segment(value, nodes, key: ValueKey(value)),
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
      await tester.pump();
      order.value = ['board', 'list', 'grid'];
      await tester.pump();
      await tester.pump();
      nodes['list']!.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(nodes['grid']!.hasPrimaryFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(nodes['board']!.hasPrimaryFocus, isTrue, reason: 'It loops.');
      expect(find.text('board on'), findsOneWidget);

      locked.value = true;
      await tester.pump();
      await tester.pump();
      expect(api.disabled, isTrue);
    },
  );
}
