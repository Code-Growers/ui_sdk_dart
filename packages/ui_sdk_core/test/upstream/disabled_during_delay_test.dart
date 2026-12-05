import 'package:fake_async/fake_async.dart';
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream disabled-during-delay.test.ts cases. A popup
/// disabled while its open delay runs stays closed.
void main() {
  for (final (name, definition) in [
    ('tooltip', tooltipPrimitive),
    ('hover card', hoverCardPrimitive),
  ]) {
    test(
      'a $name disabled while the pointer rests on its trigger doesn\'t open',
      () {
        fakeAsync((async) {
          final instance = definition.create(
            const SdkPopoverOptions.declarative(
              id: 'p',
              delay: Duration(milliseconds: 200),
            ),
          );
          instance.parts.trigger
              .resolve(const PopoverTriggerProps('t'))
              .enter();
          instance.updateOptions(
            const SdkPopoverOptions.declarative(
              id: 'p',
              delay: Duration(milliseconds: 200),
              disabled: true,
            ),
          );
          async.elapse(const Duration(milliseconds: 300));
          expect(instance.api.isOpen, isFalse);
          instance.dispose();
        });
      },
    );
  }

  test(
    'a hover card disabled while keyboard focus rests on its trigger doesn\'t open',
    () {
      fakeAsync((async) {
        final instance = hoverCardPrimitive.create(
          const SdkPopoverOptions.declarative(
            id: 'p',
            delay: Duration(milliseconds: 200),
          ),
        );
        instance.parts.trigger.resolve(const PopoverTriggerProps('t')).focus();
        instance.updateOptions(
          const SdkPopoverOptions.declarative(
            id: 'p',
            delay: Duration(milliseconds: 200),
            disabled: true,
          ),
        );
        async.elapse(const Duration(milliseconds: 300));
        expect(instance.api.isOpen, isFalse);
        instance.dispose();
      });
    },
  );

  test(
    'a popover trigger disabled while the pointer rests on it doesn\'t open the popover',
    () {
      fakeAsync((async) {
        final instance = popoverPrimitive.create(
          const SdkPopoverOptions.declarative(
            id: 'p',
            openOnHover: true,
            delay: Duration(milliseconds: 200),
          ),
        );
        instance.parts.trigger.resolve(const PopoverTriggerProps('t')).enter();
        // The renderer resolves the trigger again with its new props.
        final again = instance.parts.trigger.resolve(
          const PopoverTriggerProps('t', disabled: true),
        );
        expect(again.disabled, isTrue);
        async.elapse(const Duration(milliseconds: 300));
        expect(instance.api.isOpen, isFalse);
        instance.dispose();
      });
    },
  );

  test(
    "a submenu trigger disabled while the pointer rests on it doesn't open the submenu",
    () {
      fakeAsync((async) {
        List<MenuEntry> entries({required bool disabled}) => [
          const MenuEntry('copy', 'Copy'),
          MenuEntry(
            'share',
            'Share',
            kind: MenuEntryKind.submenu,
            disabled: disabled,
            children: const [MenuEntry('mail', 'Mail')],
          ),
        ];
        final menu = SdkMenuController(
          entries(disabled: false),
          hoverDelay: const Duration(milliseconds: 200),
        );
        menu.setOpen(true);
        menu.hover('share');
        menu.replaceEntries(entries(disabled: true));
        async.elapse(const Duration(milliseconds: 300));
        expect(menu.path, isEmpty);
        menu.dispose();
      });
    },
  );

  test(
    "a navigation menu trigger disabled while the pointer rests on it doesn't open its panel",
    () {
      fakeAsync((async) {
        NavigationItem products({required bool disabled}) => NavigationItem(
          'products',
          'Products',
          disabled: disabled,
          links: const [NavigationLink('all', 'All products', '#a')],
        );
        final nav = NavigationMenuController([
          products(disabled: false),
        ], delay: const Duration(milliseconds: 200));
        nav.hover('products');
        nav.replaceItems([products(disabled: true)]);
        async.elapse(const Duration(milliseconds: 300));
        expect(nav.value, isNull);
      });
    },
  );
}
