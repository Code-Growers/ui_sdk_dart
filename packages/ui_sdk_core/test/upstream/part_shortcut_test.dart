import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

// Ported from upstream packages/core/test/part-shortcut.test.ts: a trigger
// whose `shortcut` prop registers like a dialog's, a popover's and a
// command's.

class _Registry extends SdkShortcutRegistry {
  final registered = <String>[];
  var unregistered = 0;
  @override
  void Function() register(ShortcutBinding binding) {
    registered.add(binding.keys);
    final off = super.register(binding);
    return () {
      unregistered++;
      off();
    };
  }
}

PrimitiveDefinition<void, int, void, void> _trigger(_Registry registry) =>
    PrimitiveDefinition<void, int, void, void>(
      name: 'trigger',
      initial: (_) => 0,
      api: (_) {},
      parts: (_, _) {},
      bindings: (_) => {
        'trigger': partShortcutBinder(
          registry,
          shortcutOf: (props) => props['shortcut'] as String?,
          handler: () {},
        ),
      },
    );

void main() {
  group("a part's shortcut", () {
    test(
      'registers nothing while the part has none, so key presses never ask it',
      () {
        final registry = _Registry();
        final instance = _trigger(registry).create(null);
        addTearDown(instance.dispose);
        for (var index = 0; index < 100; index++) {
          instance.mountPart('trigger').update(const {}, {
            'id': 'trigger-$index',
          }, const {});
        }
        expect(registry.registered, isEmpty);
        expect(registry.active, isEmpty);
      },
    );

    test(
      'registers when a render adds one, again when one changes it, and unregisters when one drops it',
      () {
        final registry = _Registry();
        final instance = _trigger(registry).create(null);
        addTearDown(instance.dispose);
        final part = instance.mountPart('trigger');
        part.update(const {}, const {}, const {});
        part.update(const {}, const {'shortcut': 'mod+k'}, const {});
        part.update(const {}, const {'shortcut': 'mod+k'}, const {});
        expect(registry.registered, ['mod+k']);
        part.update(const {}, const {'shortcut': 'mod+j'}, const {});
        expect(registry.unregistered, 1);
        expect(registry.registered, ['mod+k', 'mod+j']);
        expect(registry.active.map((binding) => binding.keys), ['mod+j']);
        part.update(const {}, const {}, const {});
        expect(registry.unregistered, 2);
        expect(registry.registered, hasLength(2));
        expect(registry.active, isEmpty);
      },
    );

    test(
      'unregisters when the part unbinds, and stops hearing its renders',
      () {
        final registry = _Registry();
        final instance = _trigger(registry).create(null);
        addTearDown(instance.dispose);
        final part = instance.mountPart('trigger');
        part.update(const {}, const {'shortcut': 'mod+k'}, const {});
        part.dispose();
        expect(registry.unregistered, 1);
        expect(
          () => part.update(const {}, const {'shortcut': 'mod+j'}, const {}),
          throwsStateError,
        );
        expect(registry.registered, hasLength(1));
        expect(registry.active, isEmpty);
      },
    );
  });
}
