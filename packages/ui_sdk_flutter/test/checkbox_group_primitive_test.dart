import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

/// An authored checkbox that belongs to [group].
class _Box extends StatelessWidget {
  const _Box(this.group, this.value, {this.parent = false});
  final CheckboxGroupApi group;
  final String value;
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
        builder: (_) => GestureDetector(
          onTap: view.press,
          child: Text(
            '$value ${view.mixed ? 'mixed' : view.on}'
            '${view.disabled ? ' disabled' : ''}',
          ),
        ),
      );
    },
  );
}

void main() {
  testWidgets('authored grouped checkboxes follow their parent and field set', (
    tester,
  ) async {
    final disabled = ValueNotifier(false);
    final changes = <List<String>>[];
    late CheckboxGroupApi api;
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => ValueListenableBuilder<bool>(
            valueListenable: disabled,
            builder: (_, locked, _) => SdkFieldSet(
              legend: 'Fruit',
              disabled: locked,
              children: [
                SdkPrimitive(
                  definition: checkboxGroupPrimitive,
                  options: SdkCheckboxGroupOptions.declarative(
                    defaultValue: const ['apple'],
                    onValueChange: (change) => changes.add(change.value),
                  ),
                  builder: (instance) {
                    api = instance.api;
                    return SdkPrimitivePart(
                      slot: 'group',
                      builder: (_) => Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _Box(instance.api, 'all', parent: true),
                          _Box(instance.api, 'apple'),
                          _Box(instance.api, 'pear'),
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
    expect(find.text('all mixed'), findsOneWidget);
    await tester.tap(find.text('pear false'));
    await tester.pump();
    expect(find.text('all true'), findsOneWidget);
    await tester.tap(find.text('all true'));
    await tester.pump();
    expect(find.text('apple false'), findsOneWidget);
    expect(find.text('all false'), findsOneWidget);
    await tester.tap(find.text('all false'));
    await tester.pump();
    expect(changes, [
      ['apple', 'pear'],
      <String>[],
      ['apple', 'pear'],
    ]);
    expect(api.reset(), isTrue);
    await tester.pump();
    expect(find.text('pear false'), findsOneWidget);

    disabled.value = true;
    await tester.pump();
    await tester.pump();
    expect(api.disabled, isTrue);
    expect(find.text('pear false disabled'), findsOneWidget);
    expect(find.text('all mixed disabled'), findsOneWidget);
  });
}
