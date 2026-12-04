import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test(
    'registered tabs select, rove in rendered order and link panels',
    () async {
      final changes = <String?>[];
      final instance = tabsPrimitive.create(
        SdkTabsOptions.declarative(
          id: 't',
          onValueChange: (change) => changes.add(change.value),
        ),
      );
      addTearDown(instance.dispose);
      final api = instance.api, parts = instance.parts;
      final focused = <String>[];
      var order = ['a', 'b', 'c'];
      api.bindItemOrder(() => order);
      api.bindFocusHandler(focused.add);
      MountedPrimitivePart mount(String value, {bool disabled = false}) =>
          instance.mountPart(
            'tab',
          )..update(const {}, {'value': value, 'disabled': disabled}, const {});
      mount('c');
      mount('a', disabled: true);
      mount('b');
      expect(() => mount('b'), throwsArgumentError);
      // Before the first sync, as in a server render, the first enabled tab
      // that registered is selected.
      expect(api.value, 'c');

      await Future<void>.delayed(Duration.zero);
      expect(api.controller.values, ['a', 'b', 'c']);
      expect(
        api.value,
        'b',
        reason: 'The first enabled tab in rendered order.',
      );
      expect(changes, isEmpty);
      expect(parts.tab.resolve('b').tabStop, isTrue);
      expect(parts.tab.resolve('b').controls, 't-panel-b');
      expect(
        parts.panel.resolve(const TabPanelProps('b')).labelledBy,
        't-tab-b',
      );
      expect(parts.panel.resolve(const TabPanelProps('c')).present, isFalse);
      expect(
        parts.panel
            .resolve(const TabPanelProps('c', keepMounted: true))
            .present,
        isTrue,
      );

      // Arrow keys select automatically and skip nothing: a disabled tab
      // takes focus without being selected.
      expect(parts.tab.resolve('b').navigate('ArrowRight'), isTrue);
      expect((api.value, focused.last), ('c', 'c'));
      expect(parts.tab.resolve('c').navigate('ArrowLeft', rtl: true), isTrue);
      expect(focused.last, 'a', reason: 'The list loops.');
      expect(api.value, 'c');
      expect(parts.tab.resolve('a').tabStop, isTrue);
      expect(parts.tab.resolve('a').press(), isFalse);
      expect(parts.tab.resolve('a').navigate('Enter'), isFalse);
      expect(parts.tab.resolve('a').navigate('End'), isTrue);
      expect(focused.last, 'c');
      expect(parts.tab.resolve('b').press(), isTrue);
      expect(changes, ['c', 'b']);

      // Revealing a panel found in the page selects it.
      expect(parts.panel.resolve(const TabPanelProps('c')).reveal(), isTrue);
      expect(api.value, 'c');
    },
  );

  test('manual vertical tabs move focus without selecting', () async {
    final instance = tabsPrimitive.create(
      const SdkTabsOptions.declarative(
        defaultValue: 'b',
        orientation: TabsOrientation.vertical,
        activation: TabsActivation.manual,
        loop: false,
      ),
    );
    addTearDown(instance.dispose);
    final parts = instance.parts;
    final mounted = {
      for (final value in ['a', 'b', 'c'])
        value: instance.mountPart('tab')
          ..update(const {}, {'value': value}, const {}),
    };
    expect(instance.api.value, 'b');
    await Future<void>.delayed(Duration.zero);
    expect(parts.tab.resolve('b').navigate('ArrowRight'), isFalse);
    expect(parts.tab.resolve('b').navigate('ArrowDown'), isTrue);
    expect(instance.api.tabStop, 'c');
    expect(instance.api.value, 'b');
    expect(parts.tab.resolve('c').navigate('ArrowDown'), isTrue);
    expect(instance.api.tabStop, 'c', reason: 'The list does not loop.');

    // Removing the selected tab selects its neighbour.
    mounted['b']!.dispose();
    await Future<void>.delayed(Duration.zero);
    expect(instance.api.value, 'c');
    expect(instance.context.state, 'c');
  });

  test(
    'controlled tabs wait for their owner, and agents pick by label',
    () async {
      final requested = <String?>[];
      final registry = ObservationRegistry();
      SdkTabsOptions options(String value) => SdkTabsOptions.declarative(
        value: value,
        onValueChange: (change) => requested.add(change.value),
      );
      final instance = tabsPrimitive.create(
        options('a'),
        observer: registry,
        label: 'Sections',
      );
      addTearDown(instance.dispose);
      for (final value in ['a', 'b']) {
        instance.mountPart('tab').update(const {}, {'value': value}, const {});
      }
      instance.api.bindItemLabels(
        (value) => {'a': 'Overview', 'b': 'Billing'}[value],
      );
      await Future<void>.delayed(Duration.zero);
      expect(instance.parts.tab.resolve('b').press(), isTrue);
      expect(requested, ['b']);
      expect(instance.api.value, 'a');
      instance.updateOptions(options('b'));
      expect(instance.api.value, 'b');
      expect(instance.context.state, 'b');

      Future<AgentStatus> set(String target) async => (await registry.act([
        AgentStep('Sections', 'setValue', [target]),
      ])).status;
      instance.updateOptions(const SdkTabsOptions.declarative());
      expect(await set('Overview'), AgentStatus.completed);
      expect(instance.api.value, 'a');
      expect(await set('Missing'), AgentStatus.refused);
    },
  );
}
