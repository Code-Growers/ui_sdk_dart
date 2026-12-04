import 'dart:math' as math;

import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('logarithmic and custom scales round trip and clamp positions', () {
    expect(
      fractionOf(10, min: 1, max: 100, scale: NumberScale.log),
      closeTo(.5, 1e-12),
    );
    expect(
      valueAt(.5, min: 1, max: 100, scale: NumberScale.log),
      closeTo(10, 1e-12),
    );
    final squared = NumberScale(to: (v) => v * v, from: math.sqrt);
    expect(fractionOf(2, min: 0, max: 4, scale: squared), .25);
    expect(valueAt(.25, min: 0, max: 4, scale: squared), 2);
    expect(valueAt(2, min: 0, max: 4, scale: squared), 4);
    expect(fractionOf(-2, min: 0, max: 4, scale: squared), 0);
    expect(fractionOf(5, min: 5, max: 5), 0);
    expect(valueAt(.8, min: 5, max: 5), 5);
    expect(fractionOf(double.nan, min: 0, max: 1), 0);
  });

  test(
    'key intent respects the axis, direction, IME and modifier precedence',
    () {
      const range = NumberRange(min: 1, max: 10, step: 2, smallStep: .25);
      expect(stepFromKey('End')!.apply(1, range), 9);
      expect(stepFromKey('PageDown', alt: true)!.apply(9, range), 1);
      expect(stepFromKey('ArrowRight', rtl: true)!.apply(5, range), 3);
      expect(
        stepFromKey('ArrowRight', rtl: true, vertical: true)!.apply(5, range),
        7,
      );
      expect(stepFromKey('ArrowUp', alt: true)!.apply(5, range), 5.25);
      expect(
        stepFromKey('ArrowUp', alt: true, shift: true)!.apply(5, range),
        9,
      );
      expect(stepFromKey('ArrowLeft', arrows: NumberArrows.vertical), isNull);
      expect(stepFromKey('ArrowDown', arrows: NumberArrows.horizontal), isNull);
      expect(stepFromKey('Home', composing: true), isNull);
      expect(stepFromKey('Enter'), isNull);
    },
  );
}
