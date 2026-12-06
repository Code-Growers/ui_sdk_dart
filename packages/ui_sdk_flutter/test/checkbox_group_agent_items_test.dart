import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

class _Box extends StatelessWidget {
  const _Box(
    this.group,
    this.value,
    this.label, {
    super.key,
    this.parent = false,
  });
  final CheckboxGroupApi group;
  final String value, label;
  final bool parent;
  @override
  Widget build(BuildContext context) => SdkPrimitive(
    definition: checkboxPrimitive,
    options: SdkCheckboxOptions.declarative(
      group: group,
      value: value,
      parent: parent,
    ),
    builder: (instance) {
      final view = instance.parts.root.resolve(null);
      return SdkPrimitivePart(
        slot: 'root',
        builder: (_) => GestureDetector(onTap: view.press, child: Text(label)),
      );
    },
  );
}

// Upstream's checkbox group lists its checkboxes for agents (agent `items`).
void main() {
  testWidgets('a checkbox group lists its checkboxes in tree order', (
    tester,
  ) async {
    final registry = ObservationRegistry();
    final order = ValueNotifier(['apple', 'pear']);
    addTearDown(order.dispose);
    const labels = {'apple': 'Apple', 'pear': 'Pear'};
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => SdkPrimitive(
            definition: checkboxGroupPrimitive,
            options: const SdkCheckboxGroupOptions.declarative(),
            observer: registry,
            observationLabel: 'Fruit',
            builder: (instance) => SdkPrimitivePart(
              slot: 'group',
              builder: (_) => ValueListenableBuilder(
                valueListenable: order,
                builder: (_, values, _) => Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _Box(instance.api, '', 'All fruit', parent: true),
                    for (final value in values)
                      _Box(
                        instance.api,
                        value,
                        labels[value]!,
                        key: ValueKey(value),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    List<AgentItem> items() => registry.query(within: 'Fruit').single.items;
    expect(items().map((item) => item.label), ['Apple', 'Pear']);
    order.value = ['pear', 'apple'];
    await tester.pump();
    expect(items().map((item) => item.value), ['pear', 'apple']);
  });
}
