import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream tabs.test.ts cases.
void main() {
  PrimitiveInstance<SdkTabsOptions, String?, TabsApi, TabsParts> mount(
    SdkTabsOptions options, {
    List<String> values = const ['a', 'b', 'c'],
    Set<String> disabled = const {},
  }) {
    final instance = tabsPrimitive.create(options);
    addTearDown(instance.dispose);
    for (final value in values) {
      instance.mountPart('tab').update(const {}, {
        'value': value,
        'disabled': disabled.contains(value),
      }, const {});
    }
    return instance;
  }

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  group('keys', () {
    test(
      'horizontal lists use left and right, mirrored in right-to-left layouts',
      () {
        final c = TabsController(['a']);
        expect(c.movementForKey('ArrowRight'), TabMove.next);
        expect(c.movementForKey('ArrowLeft'), TabMove.previous);
        expect(c.movementForKey('ArrowRight', rtl: true), TabMove.previous);
        expect(c.movementForKey('ArrowLeft', rtl: true), TabMove.next);
        expect(c.movementForKey('ArrowDown'), isNull);
      },
    );

    test('vertical lists use up and down, whatever the direction', () {
      final c = TabsController(['a'], orientation: TabsOrientation.vertical);
      expect(c.movementForKey('ArrowDown', rtl: true), TabMove.next);
      expect(c.movementForKey('ArrowUp'), TabMove.previous);
      expect(c.movementForKey('ArrowRight'), isNull);
    });

    test('Home and End go to the ends', () {
      final vertical = TabsController([
        'a',
      ], orientation: TabsOrientation.vertical);
      expect(vertical.movementForKey('Home'), TabMove.first);
      expect(
        TabsController(['a']).movementForKey('End', rtl: true),
        TabMove.last,
      );
      expect(TabsController(['a']).movementForKey('a'), isNull);
    });

    test('moves wrap or stop at the ends', () {
      TabsController at(String focused, bool loop) => TabsController(
        ['a', 'b', 'c', 'd'],
        initial: focused,
        loop: loop,
        activation: TabsActivation.manual,
      );
      expect(at('d', true).move(TabMove.next), 'a');
      expect(at('a', true).move(TabMove.previous), 'd');
      expect(at('d', false).move(TabMove.next), 'd');
      expect(at('a', false).move(TabMove.previous), 'a');
      expect(at('c', true).move(TabMove.first), 'a');
      expect(at('a', true).move(TabMove.last), 'd');
    });
  });

  group('ids', () {
    test('values with spaces still make valid id references', () {
      final instance = mount(const SdkTabsOptions.declarative(id: 't'));
      expect(instance.api.tabId('two words'), 't-tab-two%20words');
      expect(instance.api.tabId('100%'), 't-tab-100%25');
      expect(instance.api.panelId('plain'), 't-panel-plain');
    });
  });

  group('selection', () {
    test('starts on the default value and renders it', () async {
      final instance = mount(
        const SdkTabsOptions.declarative(id: 't', defaultValue: 'b'),
        values: const ['a', 'b'],
      );
      final parts = instance.parts;
      for (final settled in [false, true]) {
        if (settled) await settle();
        final b = parts.tab.resolve('b'), a = parts.tab.resolve('a');
        expect((b.selected, b.tabStop), (true, true));
        expect((a.selected, a.tabStop), (false, false));
        expect(parts.panel.resolve(const TabPanelProps('a')).present, isFalse);
        expect(parts.panel.resolve(const TabPanelProps('b')).selected, isTrue);
      }
    });

    test('changing the orientation renders the parts again', () async {
      final instance = mount(
        const SdkTabsOptions.declarative(id: 't', defaultValue: 'a'),
      );
      await settle();
      var renders = 0;
      instance.context.addListener(() => renders++);
      instance.updateOptions(
        const SdkTabsOptions.declarative(
          id: 't',
          defaultValue: 'a',
          orientation: TabsOrientation.vertical,
        ),
      );
      expect(renders, greaterThan(0));
      expect(
        instance.parts.list.resolve(null).orientation,
        TabsOrientation.vertical,
      );
      expect(
        instance.parts.indicator.resolve(false).orientation,
        TabsOrientation.vertical,
      );
      expect(instance.api.value, 'a');
    });

    bool Function(String) presence(
      PrimitiveInstance<SdkTabsOptions, String?, TabsApi, TabsParts> instance,
    ) =>
        (value) => instance.parts.panel.resolve(TabPanelProps(value)).present;

    test(
      "the panel a person was on stays present when an agent's change leaves it, until a person leaves its tab",
      () async {
        final instance = mount(
          const SdkTabsOptions.declarative(id: 't', defaultValue: 'a'),
        );
        await settle();
        final panel = presence(instance);
        withChangeSource(ChangeSource.agent, () => instance.api.setValue('b'));
        expect([panel('a'), panel('b')], [true, true]);
        expect(
          instance.parts.panel.resolve(const TabPanelProps('a')).selected,
          isFalse,
        );
        instance.api.setValue('a', reason: TabChangeReason.itemPress);
        instance.api.setValue('c', reason: TabChangeReason.itemPress);
        expect([panel('a'), panel('b'), panel('c')], [false, false, true]);
      },
    );

    test(
      "a tab an agent opened itself isn't kept when the agent moves on",
      () async {
        final instance = mount(
          const SdkTabsOptions.declarative(id: 't', defaultValue: 'a'),
        );
        await settle();
        final panel = presence(instance);
        for (final value in ['b', 'a', 'c', 'a']) {
          withChangeSource(
            ChangeSource.agent,
            () => instance.api.setValue(value),
          );
        }
        expect([panel('a'), panel('b'), panel('c')], [true, false, false]);
        withChangeSource(ChangeSource.agent, () => instance.api.setValue('b'));
        expect([panel('a'), panel('b')], [true, true]);
      },
    );

    test(
      'a controlled value the app moves itself lets go of a kept panel',
      () async {
        final instance = mount(const SdkTabsOptions.declarative(value: 'a'));
        await settle();
        final panel = presence(instance);
        withChangeSource(ChangeSource.agent, () => instance.api.setValue('b'));
        instance.updateOptions(const SdkTabsOptions.declarative(value: 'b'));
        expect([panel('a'), panel('b')], [true, true]);
        instance.updateOptions(const SdkTabsOptions.declarative(value: 'a'));
        instance.updateOptions(const SdkTabsOptions.declarative(value: 'b'));
        expect([panel('a'), panel('b')], [false, true]);
      },
    );

    test(
      'an agent going back to a kept panel in controlled tabs keeps the one a person was on',
      () async {
        final instance = mount(const SdkTabsOptions.declarative(value: 'a'));
        await settle();
        final panel = presence(instance);
        void move(String value, {bool agent = false}) {
          agent
              ? withChangeSource(
                  ChangeSource.agent,
                  () => instance.api.setValue(value),
                )
              : instance.api.setValue(value);
          instance.updateOptions(SdkTabsOptions.declarative(value: value));
        }

        move('b', agent: true);
        move('c');
        move('a', agent: true);
        expect([panel('a'), panel('b'), panel('c')], [true, false, true]);
      },
    );

    test('selecting reports the value and a reason', () async {
      final changes = <ValueChange<String?, TabChangeReason>>[];
      final instance = mount(
        SdkTabsOptions.declarative(
          defaultValue: 'a',
          onValueChange: changes.add,
        ),
      );
      await settle();
      instance.api.setValue('b', reason: TabChangeReason.listNavigation);
      expect(changes.single.value, 'b');
      expect(changes.single.reason, TabChangeReason.listNavigation);
      expect(instance.api.value, 'b');
    });

    test('a cancelled change keeps the selection', () async {
      final instance = mount(
        SdkTabsOptions.declarative(
          defaultValue: 'a',
          onValueChange: (change) {
            if (change.value == 'b') change.cancel();
          },
        ),
      );
      await settle();
      expect(instance.api.setValue('b'), isFalse);
      expect(instance.api.value, 'a');
    });

    test('a controller selects from outside', () async {
      final controller = TabsController(const []);
      final instance = mount(SdkTabsOptions(controller: controller));
      instance.updateOptions(SdkTabsOptions(controller: controller));
      await settle();
      controller.select('c');
      expect(controller.selected, 'c');
      expect(instance.parts.tab.resolve('c').selected, isTrue);
      expect(instance.context.state, 'c');
    });

    test(
      'a controller never selects a disabled tab, even before tabs bind',
      () {
        final changes = <String?>[];
        final instance = mount(
          SdkTabsOptions.declarative(
            defaultValue: 'a',
            onValueChange: (change) => changes.add(change.value),
          ),
          values: const ['a', 'b'],
          disabled: const {'b'},
        );
        // Registered, but the microtask that syncs the tabs has not run.
        expect(instance.api.setValue('b'), isFalse);
        expect(instance.api.value, 'a');
        expect(changes, isEmpty);
      },
    );

    test('vertical lists say so', () {
      final vertical = mount(
        const SdkTabsOptions.declarative(orientation: TabsOrientation.vertical),
      );
      expect(
        vertical.parts.list.resolve(null).orientation,
        TabsOrientation.vertical,
      );
      final horizontal = mount(const SdkTabsOptions.declarative());
      expect(
        horizontal.parts.list.resolve(null).orientation,
        TabsOrientation.horizontal,
      );
    });
  });
}
