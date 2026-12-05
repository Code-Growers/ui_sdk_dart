import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream selects.test.ts cases whose checks reach past
/// upstream's per-part `selects` subscriptions to the state itself.
void main() {
  test("toolbar items that can't keep focus while disabled", () async {
    final bar = toolbarPrimitive.create(const SdkToolbarOptions.declarative());
    addTearDown(bar.dispose);
    for (final id in ['a', 'b', 'c']) {
      bar.mountPart('button').update(const {}, {
        'id': id,
        'focusableWhenDisabled': false,
      }, const {});
    }
    await Future<void>.delayed(Duration.zero);
    final buttons = bar.parts.button;
    buttons.resolve('b').didFocus();
    expect(buttons.resolve('b').tabStop, isTrue);

    // A disabled toolbar leaves no item to focus, so the tab stop is gone.
    bar.updateOptions(const SdkToolbarOptions.declarative(disabled: true));
    await Future<void>.delayed(Duration.zero);
    expect(
      [
        for (final id in ['a', 'b', 'c']) buttons.resolve(id).tabStop,
      ],
      [false, false, false],
    );

    bar.updateOptions(const SdkToolbarOptions.declarative());
    await Future<void>.delayed(Duration.zero);
    expect(
      [
        for (final id in ['a', 'b', 'c']) buttons.resolve(id).tabStop,
      ],
      [false, true, false],
    );
  });

  // Upstream counts how many toggles hear each stop move. Dart rebuilds parts
  // from state, so the port checks the stops the toggles show.
  test('in a toolbar', () async {
    final bar = toolbarPrimitive.create(const SdkToolbarOptions.declarative());
    addTearDown(bar.dispose);
    const keys = ['a', 'b', 'c', 'd'];
    for (final id in keys) {
      bar.api.join(id, focus: () {});
    }
    await Future<void>.delayed(Duration.zero);
    final buttons = bar.parts.button;
    List<bool> stops() => [for (final id in keys) buttons.resolve(id).tabStop];
    expect(stops(), [true, false, false, false]);
    buttons.resolve('c').didFocus();
    expect(stops(), [false, false, true, false]);
    bar.updateOptions(const SdkToolbarOptions.declarative(disabled: true));
    // Disabling the toolbar reaches every toggle.
    expect(
      [for (final id in keys) buttons.resolve(id).disabled],
      [true, true, true, true],
    );
  });

  test(
    'the toggle that claimed the stop gives it up when the first check moves it',
    () async {
      final owner = toggleGroupPrimitive.create(
        const ToggleGroupOptions.declarative(),
      );
      addTearDown(owner.dispose);
      final toggles = [
        for (final value in ['a', 'b', 'c'])
          togglePrimitive.create(ToggleOptions(group: owner.api, value: value)),
      ];
      for (final toggle in toggles) {
        addTearDown(toggle.dispose);
      }
      List<int?> stops() => [for (final t in toggles) t.api.tabIndex];
      // Before anything binds, the first toggle claims the stop.
      expect(stops(), [0, -1, -1]);
      // With the last one pressed, the first check moves the stop to it.
      owner.api.setValue(['c']);
      await Future<void>.delayed(Duration.zero);
      expect(stops(), [-1, -1, 0]);
    },
  );
}
