import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test(
    'automatic navigation visits disabled tabs and requests controlled selection',
    () {
      final changes = <String?>[];
      final tabs = TabsController(
        ['a', 'b', 'c'],
        disabled: {'b'},
        controlled: true,
        initial: 'a',
        onChange: (e) {
          changes.add(e.value);
          if (e.value == null) e.cancel();
        },
      );
      expect(tabs.move(TabMove.next), 'b');
      expect(changes, isEmpty);
      expect(tabs.move(TabMove.next), 'c');
      expect(changes, ['c']);
      expect(tabs.selected, 'a');
      tabs.syncSelection('c');
      expect(tabs.selected, 'c');
      expect(tabs.select(null), false);
      expect(tabs.selected, 'c');
    },
  );
  test(
    'undo keeps the recorded tab identity when a label reuses its key',
    () async {
      final tabs = TabsController(['old', 'current', 'other']);
      final registry = ObservationRegistry();
      final history = SdkHistory(registry);
      final binding = ValueObservationBinding<String?>();
      var choices = const [
        AgentItem('old', 'Old view'),
        AgentItem('current', 'Current view'),
        AgentItem('other', 'old'),
      ];
      tabs.bindObservation(
        binding,
        registry,
        label: 'Views',
        items: () => choices,
      );
      expect(
        (await registry.act([
          AgentStep('Views', 'setValue', ['Current view']),
        ])).status,
        AgentStatus.completed,
      );
      choices = choices.sublist(1);
      expect(history.seek(0), isFalse);
      expect(tabs.selected, 'current');
      choices = [const AgentItem('old', 'Restored view'), ...choices];
      expect(history.seek(0), isTrue);
      expect(tabs.selected, 'old');
      binding.dispose();
      history.dispose();
    },
  );

  test('navigation wraps and selection requires activation', () {
    final tabs = TabsController(
      ['a', 'b', 'c'],
      disabled: {'b'},
      activation: TabsActivation.manual,
    );
    expect(tabs.move(TabMove.previous), 'c');
    expect(tabs.move(TabMove.next), 'a');
    expect(tabs.move(TabMove.last), 'c');
    expect(tabs.selected, 'a');
    tabs.activate('b');
    expect(tabs.selected, 'a');
    tabs.activate('c');
    expect(tabs.selected, 'c');
    expect(tabs.move(TabMove.first), 'a');
  });
  test('all disabled and empty collections have no tab stop', () {
    for (final values in [
      <String>[],
      ['a'],
    ]) {
      final tabs = TabsController(values, disabled: values.toSet());
      expect(tabs.selected, isNull);
      expect(tabs.move(TabMove.next), isNull);
    }
  });
}
