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
      expect(
        selectValueLabel(
          ['Apple', 'Banana', 'Pear'],
          maxLabels: 2,
          getMoreLabel: (n) => '$n más',
          locale: 'es',
        ),
        'Apple, Banana y 1 más',
      );
    },
  );

  test('joinConjunction follows each language, and English by default', () {
    expect(joinConjunction(['A', 'B', 'C']), 'A, B, and C');
    expect(joinConjunction(['A', 'B'], locale: 'en-GB'), 'A and B');
    expect(joinConjunction(['A', 'B', 'C'], locale: 'fr'), 'A, B et C');
    expect(joinConjunction(['A', 'B', 'C'], locale: 'de_DE'), 'A, B und C');
    expect(joinConjunction(['Paz', 'Iglesia'], locale: 'es'), 'Paz e Iglesia');
    expect(joinConjunction(['A', 'B'], locale: 'ja'), 'A、B');
    expect(joinConjunction(['A', 'B', 'C'], locale: 'zh'), 'A、B和C');
    expect(joinConjunction(['A', 'B', 'C'], locale: 'xx'), 'A, B, and C');
    expect(joinConjunction(['A']), 'A');
  });
}
