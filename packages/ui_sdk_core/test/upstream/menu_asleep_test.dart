import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream menu-asleep.test.ts cases that observe
/// behavior. Upstream's lazy ("asleep") api construction itself is a JS
/// optimization with no Dart counterpart.
void main() {
  group('a closed menu', () {
    test(
      "runs its trigger's shortcut and its items' shortcuts while it sleeps",
      () {
        final actions = <String>[];
        final c = SdkMenuController(const [
          MenuEntry('save', 'Save', shortcut: 'mod+s'),
        ], onAction: actions.add);
        addTearDown(c.dispose);
        final registry = SdkShortcutRegistry();
        c.registerShortcutTrigger(
          'mod+f',
          available: () => true,
          target: () => (key: 'file-trigger', payload: null),
        );
        c.registerShortcuts(registry);
        bool press(String key) =>
            registry.dispatch(ShortcutPress(key, control: true), apple: false);
        expect(press('s'), isTrue);
        expect(actions, ['save']);
        expect(c.open, isFalse);
        expect(press('f'), isTrue);
        expect(c.open, isTrue);
        expect(c.activeTrigger, 'file-trigger');
      },
    );

    test('stays asleep when its content state is read while closed', () {
      final instance = menuPrimitive.create(
        const SdkMenuOptions.declarative(
          id: 'file',
          items: [MenuEntry('save', 'Save')],
        ),
      );
      addTearDown(instance.dispose);
      final content = instance.parts.content.resolve(null);
      expect(content.open, isFalse);
      expect(content.depth, 0);
      expect(instance.context.state, isFalse);
    });
  });
}
