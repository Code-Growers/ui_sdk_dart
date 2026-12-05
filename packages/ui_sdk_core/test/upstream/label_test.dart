import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream label.test.ts and labels-locale.test.ts
/// cases that do not need a DOM. Naming controls through aria-labelledby is
/// renderer work, covered by the Jaspr label browser tests.
void main() {
  test('a label renders an id, which a control it names points at', () {
    final label = labelPrimitive.create(const SdkLabelOptions(id: 'l'));
    addTearDown(label.dispose);
    expect(label.parts.root.resolve(null).id, 'l');
  });

  test(
    'the default count, which is English, joins in English on a page in another language',
    () {
      expect(
        selectValueLabel(['Apple', 'Banana', 'Orange', 'Pear'], maxLabels: 2),
        'Apple, Banana, and 2 more',
      );
    },
  );
}
