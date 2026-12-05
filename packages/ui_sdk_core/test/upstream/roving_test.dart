import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream roving.test.ts cases. Upstream tests a shared
/// rovingStop helper; the Dart port computes the stop per component, so the
/// cases run against the toolbar, tabs and menubar that use it.
void main() {
  group('the tab stop', () {
    test('a remembered item keeps it while it can take focus', () {
      final c = ToolbarController([]);
      final layout = ToolbarComposition(c)
        ..sync(const [
          ToolbarItem.button('a', 'A'),
          ToolbarItem.button('b', 'B'),
        ]);
      c.didFocus('b', layout: layout);
      expect(layout.tabStop, 'b');
      layout.sync(const [
        ToolbarItem.button('a', 'A'),
        ToolbarItem.button(
          'b',
          'B',
          disabled: true,
          focusableWhenDisabled: false,
        ),
      ]);
      expect(layout.tabStop, 'a');
      layout.sync(const [ToolbarItem.button('a', 'A')]);
      expect(layout.tabStop, 'a');
    });

    test(
      'otherwise the first preferred enabled item, then the first enabled one',
      () async {
        // In tabs the selected tab is the preferred one.
        Future<String?> stop(String? selected, Set<String> disabled) async {
          final instance = tabsPrimitive.create(
            SdkTabsOptions.declarative(defaultValue: selected),
          );
          addTearDown(instance.dispose);
          for (final value in ['a', 'b']) {
            instance.mountPart('tab').update(const {}, {
              'value': value,
              'disabled': disabled.contains(value),
            }, const {});
          }
          await Future<void>.delayed(Duration.zero);
          return instance.api.tabStop;
        }

        expect(await stop('b', const {}), 'b');
        expect(await stop('b', const {'b'}), 'a');
        expect(await stop(null, const {'a'}), 'b');
      },
    );

    test(
      'a group where every item is disabled keeps a focusable one, unless none can take focus',
      () {
        final all = ToolbarComposition(ToolbarController([]))
          ..sync(const [
            ToolbarItem.button('a', 'A', disabled: true),
            ToolbarItem.button('b', 'B', disabled: true),
          ]);
        expect(all.tabStop, 'a');
        final none = ToolbarComposition(ToolbarController([]))
          ..sync(const [
            ToolbarItem.button(
              'a',
              'A',
              disabled: true,
              focusableWhenDisabled: false,
            ),
          ]);
        expect(none.tabStop, isNull);
      },
    );
  });

  group('text fields in a roving group', () {
    ToolbarController fields({bool vertical = false}) => ToolbarController([
      const ToolbarItem.button('before', 'Before'),
      const ToolbarItem.input('f', 'Field'),
      const ToolbarItem.button('after', 'After'),
    ], vertical: vertical);
    ToolbarSelection at(int start, [int? end]) =>
        (start: start, end: end ?? start, length: 5);

    test(
      'Left and Right leave only from the end they point at, with nothing selected',
      () {
        expect(fields().key('f', 'ArrowRight', selection: at(5)), isTrue);
        expect(fields().key('f', 'ArrowRight', selection: at(2)), isFalse);
        expect(fields().key('f', 'ArrowLeft', selection: at(0)), isTrue);
        expect(fields().key('f', 'ArrowLeft', selection: at(0, 3)), isFalse);
      },
    );

    test('right to left, the arrows swap', () {
      expect(
        fields().key('f', 'ArrowLeft', rtl: true, selection: at(5)),
        isTrue,
      );
      expect(
        fields().key('f', 'ArrowRight', rtl: true, selection: at(0)),
        isTrue,
      );
      expect(
        fields().key('f', 'ArrowRight', rtl: true, selection: at(5)),
        isFalse,
      );
    });

    test(
      'Home and End stay with the field, and Up and Down only with fields that use them',
      () {
        expect(fields().key('f', 'Home', selection: at(0)), isFalse);
        expect(fields().key('f', 'End', selection: at(5)), isFalse);
        expect(
          fields(vertical: true).key('f', 'ArrowUp', selection: at(0)),
          isTrue,
        );
        final multiline = ToolbarController([
          const ToolbarItem.button('before', 'Before'),
          const ToolbarItem.input('f', 'Field', multiline: true),
        ], vertical: true);
        expect(multiline.key('f', 'ArrowUp', selection: at(0)), isFalse);
      },
    );

    test('fields without a caret never keep arrows', () {
      // A field with no caret reports no selection.
      expect(fields().key('f', 'ArrowRight'), isTrue);
    });
  });

  group('servers render one tab stop', () {
    test('the first enabled toolbar item claims it, whatever the part', () {
      final bar = toolbarPrimitive.create(
        const SdkToolbarOptions.declarative(),
      );
      addTearDown(bar.dispose);
      bar.mountPart('button').update(const {}, {
        'id': 'a',
        'disabled': true,
      }, const {});
      final link = bar.mountPart('link')
        ..update(const {}, {'id': 'b'}, const {});
      bar.mountPart('input').update(const {}, {'id': 'c'}, const {});
      // Before the parts sync, as on a server.
      final parts = bar.parts;
      expect(parts.button.resolve('a').tabStop, isFalse);
      expect(parts.link.resolve('b').tabStop, isTrue);
      expect(parts.input.resolve('c').tabStop, isFalse);
      // Rendering again keeps the same claim.
      link.update(const {}, {'id': 'b'}, const {});
      expect(parts.link.resolve('b').tabStop, isTrue);
    });

    test(
      "a disabled item that can't take focus is disabled as a button and a link, and never claims it",
      () {
        final bar = toolbarPrimitive.create(
          const SdkToolbarOptions.declarative(),
        );
        addTearDown(bar.dispose);
        bar.mountPart('button').update(const {}, {
          'id': 'a',
          'disabled': true,
          'focusableWhenDisabled': false,
        }, const {});
        final a = bar.parts.button.resolve('a');
        expect((a.disabled, a.focusable, a.tabStop), (true, false, false));
      },
    );

    test("a menubar's first enabled trigger claims it", () {
      final menus = [for (var i = 0; i < 3; i++) SdkMenuController(const [])];
      final bar = MenubarController([
        MenubarEntry('a', 'A', menus[0], disabled: true),
        MenubarEntry('b', 'B', menus[1]),
        MenubarEntry('c', 'C', menus[2]),
      ]);
      addTearDown(() {
        bar.dispose();
        for (final menu in menus) {
          menu.dispose();
        }
      });
      expect(bar.active, 'b');
    });
  });
}
