import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test(
    'registered radios share a tab stop and arrow keys select in rendered order',
    () async {
      final changes = <String?>[];
      final instance = radioGroupPrimitive.create(
        SdkRadioGroupOptions.declarative(
          name: 'size',
          onValueChange: (change) => changes.add(change.value),
        ),
      );
      addTearDown(instance.dispose);
      final api = instance.api, parts = instance.parts;
      final focused = <String>[], pressed = <String>[];
      var order = ['s', 'm', 'l', 'xl'];
      api.bindItemOrder(() => order);
      api.bindFocusHandler(focused.add);
      api.bindPressHandler(pressed.add);
      MountedPrimitivePart mount(String value, {bool disabled = false}) =>
          instance.mountPart(
            'root',
          )..update(const {}, {'value': value, 'disabled': disabled}, const {});
      // Registration order differs from rendered order.
      mount('l');
      mount('s', disabled: true);
      final m = mount('m');
      mount('xl');
      expect(
        () => mount('m'),
        throwsArgumentError,
        reason: 'Radio values are unique.',
      );

      // The rendered order is read after the radios register.
      await Future<void>.delayed(Duration.zero);
      expect(api.items, ['s', 'm', 'l', 'xl']);
      expect(api.tabStop, 'm');
      expect(parts.root.resolve('s').disabled, isTrue);
      expect(parts.input.resolve('m').name, 'size');

      expect(parts.root.resolve('m').navigate('ArrowDown'), isTrue);
      expect((api.value, focused.last), ('l', 'l'));
      expect(parts.root.resolve('l').tabStop, isTrue);
      expect(parts.root.resolve('l').navigate('ArrowLeft', rtl: true), isTrue);
      expect(api.value, 'xl');
      // The group loops and skips the disabled radio.
      expect(parts.root.resolve('xl').navigate('ArrowRight'), isTrue);
      expect(api.value, 'm');
      expect(parts.root.resolve('m').navigate('End'), isTrue);
      expect(api.value, 'xl');
      expect(parts.root.resolve('xl').navigate('Enter'), isFalse);
      expect(changes, ['l', 'xl', 'm', 'xl']);
      expect(pressed, changes);

      expect(parts.root.resolve('s').press(), isFalse);
      expect(parts.root.resolve('m').press(), isTrue);
      expect(
        parts.indicator.resolve(const RadioIndicatorProps('m')).present,
        isTrue,
      );
      expect(
        parts.indicator.resolve(const RadioIndicatorProps('l')).present,
        isFalse,
      );
      expect(
        parts.indicator
            .resolve(const RadioIndicatorProps('l', keepMounted: true))
            .present,
        isTrue,
      );

      // Disabling the selected radio moves the tab stop.
      m.update(const {}, {'value': 'm', 'disabled': true}, const {});
      await Future<void>.delayed(Duration.zero);
      expect(api.tabStop, 'l');
      api.focus();
      expect(focused.last, 'l');
      m.dispose();
      order = ['s', 'l', 'xl'];
      await Future<void>.delayed(Duration.zero);
      expect(api.items, ['s', 'l', 'xl']);

      expect(api.reset(), isTrue);
      expect(api.value, isNull);
    },
  );

  test('a controlled, read-only group moves focus without selecting', () {
    final requested = <String?>[];
    final instance = radioGroupPrimitive.create(
      SdkRadioGroupOptions.declarative(
        value: 'a',
        loop: false,
        onValueChange: (change) => requested.add(change.value),
      ),
    );
    addTearDown(instance.dispose);
    final api = instance.api, parts = instance.parts;
    for (final value in ['a', 'b', 'c']) {
      instance.mountPart('root').update(const {}, {'value': value}, const {});
    }
    final focused = <String>[];
    api.bindFocusHandler(focused.add);
    expect(parts.root.resolve('a').navigate('ArrowUp'), isTrue);
    expect(focused, ['a'], reason: 'The group does not loop.');
    expect(parts.root.resolve('a').navigate('ArrowDown'), isTrue);
    expect(requested, ['b']);
    expect(api.value, 'a');
    instance.updateOptions(
      SdkRadioGroupOptions.declarative(
        value: 'b',
        readOnly: true,
        onValueChange: (change) => requested.add(change.value),
      ),
    );
    expect(instance.context.state, 'b');
    expect(parts.root.resolve('b').navigate('ArrowDown'), isTrue);
    expect(focused.last, 'c');
    expect(api.value, 'b');
    expect(parts.root.resolve('c').press(), isFalse);
    expect(requested, ['b']);
    instance.context.setFormDisabled(true);
    expect(parts.root.resolve('b').tabStop, isFalse);
    expect(parts.group.resolve(null).disabled, isTrue);
  });

  test('agents choose radios by value or visible label', () async {
    final registry = ObservationRegistry();
    final controller = RadioController<String>(
      ['card', 'cash', 'bank'],
      disabledItems: {'bank'},
    );
    final instance = radioGroupPrimitive.create(
      SdkRadioGroupOptions(controller: controller),
      observer: registry,
      label: 'Payment',
    );
    addTearDown(instance.dispose);
    for (final value in ['card', 'cash', 'bank']) {
      instance.mountPart('root').update(const {}, {'value': value}, const {});
    }
    instance.api.bindItemLabels(
      (value) => {'card': 'Credit card', 'cash': 'Cash'}[value],
    );
    Future<AgentStatus> set(Object? target) async => (await registry.act([
      AgentStep('Payment', 'setValue', [target]),
    ])).status;
    expect(await set('Credit card'), AgentStatus.completed);
    expect(controller.value, 'card');
    expect(await set('cash'), AgentStatus.completed);
    expect(instance.context.state, 'cash');
    expect(await set('bank'), AgentStatus.refused);
    expect(await set('Cheque'), AgentStatus.refused);
    expect(controller.value, 'cash');
  });
}
