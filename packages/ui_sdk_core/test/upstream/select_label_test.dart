import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream select-label.test.ts cases.
void main() {
  Future<void> settle() => Future<void>.delayed(Duration.zero);

  PrimitiveInstance<SdkSelectOptions, List<String>, SelectApi, SelectParts>
  priority() {
    final instance = selectPrimitive.create(
      const SdkSelectOptions.declarative(id: 'priority', items: []),
    );
    addTearDown(instance.dispose);
    return instance;
  }

  String? labelledBy(
    PrimitiveInstance<SdkSelectOptions, List<String>, SelectApi, SelectParts>
    instance,
  ) => instance.parts.trigger.resolve(null).labelledBy;

  test('the trigger points at its label before anything binds', () {
    expect(labelledBy(priority()), 'priority-label');
  });

  test('a trigger bound with its label keeps the reference', () async {
    final instance = priority();
    final label = instance.mountPart('label')
      ..update(const {}, const {}, const {});
    final trigger = instance.mountPart('trigger')
      ..update(const {}, const {}, const {});
    await settle();
    expect(labelledBy(instance), 'priority-label');
    label.dispose();
    trigger.dispose();
  });

  test('a trigger bound without a label drops the reference', () async {
    final instance = priority();
    final trigger = instance.mountPart('trigger')
      ..update(const {}, const {}, const {});
    await settle();
    expect(labelledBy(instance), isNull);
    trigger.dispose();
  });
}
