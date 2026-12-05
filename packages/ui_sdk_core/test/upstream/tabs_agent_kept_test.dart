import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream tabs-agent-kept.test.ts cases.
void main() {
  PrimitiveInstance<SdkTabsOptions, String?, TabsApi, TabsParts> mount(
    SdkTabsOptions options,
  ) {
    final instance = tabsPrimitive.create(options);
    addTearDown(instance.dispose);
    for (final value in ['a', 'b']) {
      instance.mountPart('tab').update(const {}, {'value': value}, const {});
    }
    return instance;
  }

  test("a bound panel an agent's change leaves never reads absent", () async {
    final instance = mount(const SdkTabsOptions.declarative(defaultValue: 'a'));
    await Future<void>.delayed(Duration.zero);
    bool present() =>
        instance.parts.panel.resolve(const TabPanelProps('a')).present;
    final seen = <bool>[];
    instance.context.addListener(() => seen.add(present()));
    instance.api.controller.addListener(() => seen.add(present()));
    withChangeSource(ChangeSource.agent, () => instance.api.setValue('b'));
    expect(seen, isNotEmpty);
    expect(seen, isNot(contains(false)));
    expect(present(), isTrue);
  });

  test('a change that is refused keeps nothing', () async {
    final instance = mount(
      SdkTabsOptions.declarative(
        defaultValue: 'a',
        onValueChange: (change) => change.cancel(),
      ),
    );
    await Future<void>.delayed(Duration.zero);
    expect(
      withChangeSource(ChangeSource.agent, () => instance.api.setValue('b')),
      isFalse,
    );
    expect(instance.api.kept, isEmpty);
  });
}
