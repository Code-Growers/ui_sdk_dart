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
              return Text('$value ${view.checked ? 'on' : 'off'}');
            },
          ),
        );
      },
    );
  }
}

void main() {
  testWidgets('a typed segment joins the surrounding toolbar in tree order', (
    tester,
  ) async {
    final nodes = <String, FocusNode>{};
    late ToolbarParts toolbar;
    late RadioGroupApi segments;
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => SdkPrimitive(
            definition: toolbarPrimitive,
            options: const SdkToolbarOptions.declarative(),
            builder: (instance) {
              toolbar = instance.parts;
              Widget button(String id) => SdkPrimitivePart(
                slot: 'button',
                properties: {'id': id},
                builder: (_) => Focus(
                  child: Builder(
                    builder: (context) {
                      nodes[id] = Focus.of(context);
                      return Text(id);
                    },
                  ),
                ),
              );
              return Column(
                children: [
                  button('before'),
                  SdkPrimitive(
                    definition: segmentedControlPrimitive,
                    options: SdkSegmentedControlOptions.declarative(
                      defaultValue: 'list',
                      toolbar: instance.api,
                    ),
                    builder: (instance) {
                      segments = instance.api;
                      return Column(
                        children: [
                          _Segment('list', nodes),
                          _Segment('grid', nodes),
                        ],
                      );
                    },
                  ),
                  button('after'),
                ],
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(toolbar.button.resolve('before').navigate('ArrowRight'), isTrue);
    await tester.pump();
    expect(nodes['list']!.hasPrimaryFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(nodes['grid']!.hasPrimaryFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(nodes['after']!.hasPrimaryFocus, isTrue);
    expect(segments.value, 'list');
  });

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
