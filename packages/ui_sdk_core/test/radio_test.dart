import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test(
    'an agent chooses numeric items by label and warns on exact keys',
    () async {
      final radio = RadioController<int>([2, 9]);
      final registry = ObservationRegistry();
      final binding = ValueObservationBinding<int?>();
      addTearDown(binding.dispose);
      radio.bindObservation(
        binding,
        registry,
        component: 'radio',
        label: 'Numbered choices',
        locked: () => false,
        choices: () => const [
          MapEntry(2, AgentItem('2', 'Two')),
          MapEntry(9, AgentItem('9', '2')),
        ],
      );
      final named = await registry.act([
        AgentStep('Numbered choices', 'setValue', ['Two']),
      ]);
      expect(named.status, AgentStatus.completed);
      expect(radio.value, 2);
      radio.setValue(9);
      final numeric = await registry.act([
        AgentStep('Numbered choices', 'setValue', [2]),
      ]);
      expect(numeric.status, AgentStatus.completed);
      expect(radio.value, 2);
      expect(
        numeric.steps.single.warning,
        contains('label of the item with value 9'),
      );
    },
  );

  test(
    'a unique label resolves the original object even when serialized keys collide',
    () async {
      final first = Object(), second = Object();
      final radio = RadioController([first, second]);
      final registry = ObservationRegistry();
      final binding = ValueObservationBinding<Object?>();
      radio.bindObservation(
        binding,
        registry,
        component: 'radio',
        label: 'Choices',
        locked: () => false,
        choices: () => [
          MapEntry(first, const AgentItem('same', 'One')),
          MapEntry(second, const AgentItem('same', 'Two')),
        ],
      );
      Future<AgentStatus> select(Object? input) async => (await registry.act([
        AgentStep('Choices', 'setValue', [input]),
      ])).status;
      expect(await select('same'), AgentStatus.refused);
      expect(await select('Two'), AgentStatus.completed);
      expect(radio.value, same(second));
      expect(await select(first), AgentStatus.completed);
      expect(radio.value, same(first));
      binding.dispose();
    },
  );

  test('owner acknowledgements wait for the request to be accepted', () {
    var veto = true;
    late final RadioController<String> c;
    c = RadioController(
      ['a', 'b'],
      initial: 'a',
      controlled: true,
      onChange: (event) {
        c.syncValue(event.value);
        expect(c.value, 'a');
        if (veto) event.cancel();
      },
    );
    var notifications = 0;
    c.addListener(() => notifications++);
    expect(c.press('b'), isFalse);
    expect(c.value, 'a');
    expect(notifications, 0);
    veto = false;
    expect(c.press('b'), isTrue);
    expect(c.value, 'b');
    expect(notifications, 1);
  });
  test(
    'a controlled selection persists across reset until a default is supplied',
    () {
      final requested = <String?>[];
      final c = RadioController(
        ['a', 'b'],
        initial: 'a',
        controlled: true,
        onChange: (e) => requested.add(e.value),
      );
      c.syncValue('b');
      expect(c.reset(), false);
      c.setDefault('a');
      expect(c.reset(), true);
      expect(requested, ['a']);
      expect(c.value, 'b');
      final disabled = RadioController(
        ['a', 'b'],
        initial: 'a',
        disabled: true,
      );
      expect(disabled.restore('b'), true);
      expect(disabled.reset(), true);
      expect(disabled.value, 'a');
    },
  );
  test('roving choice skips disabled values and respects cancellation', () {
    final c = RadioController(
      ['a', 'b', 'c'],
      disabledItems: {'b'},
      onChange: (e) {
        if (e.reason == RadioReason.itemPress) e.cancel();
      },
    );
    expect(c.tabStop, 'a');
    expect(c.navigate('a', 1), 'c');
    expect(c.value, 'c');
    expect(c.navigate('c', 1), 'a');
    expect(c.press('c'), isFalse);
    expect(c.value, 'a');
  });
  test('rating writes require a selectable score and normalize thirds', () {
    final changes = <double?>[];
    final rating = RatingController(
      initial: 3,
      onChange: (event) => changes.add(event.value),
    );
    for (final invalid in [4.5, -1.0, 6.0, double.nan, double.infinity]) {
      expect(rating.setValue(invalid), isFalse);
      expect(rating.value, 3);
    }
    expect(changes, isEmpty);
    final thirds = RatingController(step: 1 / 3);
    expect(thirds.setValue(2 / 3), isTrue);
    expect(thirds.value, .6667);
    expect(thirds.setValue(.65), isFalse);
    expect(thirds.setValue(null), isTrue);
    expect(thirds.value, isNull);
  });

  test(
    'fractional rating preview is transient and bounded arrows stay at the end',
    () {
      final c = RatingController(step: 0.5, initial: 2.5, deselectable: true);
      expect(c.fill(3), 0.5);
      c.preview(4);
      expect(c.fill(3), 1);
      expect(c.value, 2.5);
      c.preview(null);
      c.radio.press(2.5);
      expect(c.value, isNull);
      c.radio.setValue(5);
      c.radio.navigate(5, 1);
      expect(c.value, 5);
      expect(
        RatingController(initial: 4.2, readOnly: true).fill(5),
        closeTo(.2, .0001),
      );
    },
  );
}
