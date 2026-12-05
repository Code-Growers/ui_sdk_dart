import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Port of the pinned upstream move-key-step.test.ts case.
void main() {
  test('Alt with an arrow nudges by a step below 1 and lands on that grid', () {
    final c = MoveController(initial: const {'a': (x: 4.5, y: 0.0)}, step: 0.5);
    expect(c.handleKey('a', 'ArrowRight', alt: true), isTrue);
    expect(c.handleKey('a', 'ArrowRight', alt: true), isTrue);
    expect(c.handleKey('a', 'ArrowDown', alt: true), isTrue);
    expect(c.positions['a'], (x: 5.5, y: 0.5));
  });
}
