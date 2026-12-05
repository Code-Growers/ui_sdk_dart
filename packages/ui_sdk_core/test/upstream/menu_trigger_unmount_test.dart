import 'dart:async';

import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream menu-trigger-unmount.test.ts cases.
///
/// Upstream binds trigger parts to elements; here a detached trigger is a
/// keyed [SdkMenuController.registerAgentTrigger] registration, which is what
/// the renderers' detached triggers do while they are mounted.
void main() {
  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 20));

  ({
    SdkMenuController menu,
    Map<String, void Function()> unbind,
    void Function(String) bind,
  })
  setup() {
    final menu = SdkMenuController(const [MenuEntry('copy', 'Copy')]);
    final unbind = <String, void Function()>{};
    void bind(String id) => unbind[id] = menu.registerAgentTrigger(
      () => (key: id, payload: id),
      key: id,
    );
    bind('first');
    bind('second');
    addTearDown(menu.dispose);
    return (menu: menu, unbind: unbind, bind: bind);
  }

  group('a menu whose trigger leaves the page', () {
    test('closes when the trigger that opened it leaves', () async {
      final reasons = <MenuReason>[];
      final menu = SdkMenuController(const [
        MenuEntry('copy', 'Copy'),
      ], onOpenChange: (change) => reasons.add(change.reason));
      addTearDown(menu.dispose);
      final unbind = menu.registerAgentTrigger(
        () => (key: 'first', payload: 'first'),
        key: 'first',
      );
      menu.triggerFrom('first', payload: 'first');
      expect(menu.open, isTrue);
      unbind();
      await settle();
      expect(menu.open, isFalse);
      expect(reasons, [MenuReason.trigger, MenuReason.unmount]);
    });

    test(
      'stays open when the trigger binds again, like under StrictMode',
      () async {
        final s = setup();
        s.menu.triggerFrom('first', payload: 'first');
        s.unbind['first']!();
        s.bind('first');
        await settle();
        expect(s.menu.open, isTrue);
      },
    );

    test(
      "stays open when the trigger binds again a microtask later, like a web component's swapped button",
      () async {
        final s = setup();
        s.menu.triggerFrom('first', payload: 'first');
        s.unbind['first']!();
        scheduleMicrotask(() => scheduleMicrotask(() => s.bind('first')));
        await settle();
        expect(s.menu.open, isTrue);
      },
    );

    test('stays open when another trigger leaves', () async {
      final s = setup();
      s.menu.triggerFrom('first', payload: 'first');
      s.unbind['second']!();
      await settle();
      expect(s.menu.open, isTrue);
    });
  });
}
