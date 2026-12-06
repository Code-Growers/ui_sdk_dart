import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of upstream accordion.test.ts cases once listed as N/A. Upstream's
/// store is the instance's context listener in Dart.
PrimitiveInstance<AccordionOptions, List<String>, AccordionApi, AccordionParts>
_create(AccordionOptions options) {
  final instance = accordionPrimitive.create(options);
  addTearDown(instance.dispose);
  return instance;
}

void main() {
  test('arrays with the same items are the same value', () {
    final instance = _create(
      const AccordionOptions.declarative(value: ['a', 'b'], multiple: true),
    );
    var notified = 0;
    instance.context.addListener(() => notified++);
    instance.updateOptions(
      AccordionOptions.declarative(value: List.of(['a', 'b']), multiple: true),
    );
    expect(notified, 0);
    instance.updateOptions(
      const AccordionOptions.declarative(value: ['b', 'a'], multiple: true),
    );
    expect(notified, 1);
    instance.updateOptions(
      const AccordionOptions.declarative(value: [], multiple: true),
    );
    notified = 0;
    instance.updateOptions(
      AccordionOptions.declarative(value: List.of(<String>[]), multiple: true),
    );
    expect(notified, 0);
  });

  test("a store doesn't render again for an equal array", () {
    final instance = _create(const AccordionOptions.declarative(value: ['a']));
    var notified = 0;
    instance.context.addListener(() => notified++);
    instance.updateOptions(AccordionOptions.declarative(value: List.of(['a'])));
    expect(notified, 0);
    instance.updateOptions(
      const AccordionOptions.declarative(value: ['a', 'b'], multiple: true),
    );
    expect(notified, 1);
  });
}
