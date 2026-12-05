import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

// Ported from upstream packages/core/test/observe.test.ts. Upstream's dial
// commits its value at the end of a drag and reports every turn; here it is
// the binding a renderer gives such a component: steps then a commit for the
// value, plain changes for the turns.
class Dial {
  Dial(ObservationRegistry registry)
    : binding = registry.attach('dial', label: 'Volume');
  final ObservedControl binding;
  num value = 0;
  int turns = 0;

  void setValue(num next) {
    binding.change('value', value, next, 'imperative');
    value = next;
  }

  void drag(num next) {
    binding.change('value', value, next, 'drag', step: true);
    value = next;
  }

  void release() => binding.commit('value', value, 'drag');

  void turn() {
    binding.change('turns', turns, turns + 1, 'turn');
    turns++;
  }
}

void main() {
  test('reports a committed key set from code as it changes, and the next '
      'commit starts from it', () {
    final registry = ObservationRegistry();
    final changes = <ObservedChange>[];
    registry.observe(changes.add);
    final volume = Dial(registry);
    volume.setValue(50);
    // A commit with no steps before it, like one a call from code makes,
    // isn't reported again.
    volume.release();
    withChangeSource(ChangeSource.mouse, () {
      volume.drag(60);
      volume.release();
    });
    expect(
      [for (final c in changes) (c.value, c.previous, c.reason)],
      [(50, 0, 'imperative'), (60, 50, 'drag')],
    );
    expect(changes.last.source, ChangeSource.mouse);
  });

  test("reports every change to a key the component doesn't commit", () {
    final registry = ObservationRegistry();
    final changes = <ObservedChange>[];
    registry.observe(changes.add);
    final volume = Dial(registry);
    withChangeSource(ChangeSource.mouse, () {
      volume.turn();
      volume.turn();
    });
    expect(
      [for (final c in changes) (c.key, c.value, c.previous)],
      [('turns', 1, 0), ('turns', 2, 1)],
    );
  });
}
