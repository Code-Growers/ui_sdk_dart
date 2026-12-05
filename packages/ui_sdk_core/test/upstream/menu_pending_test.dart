import 'dart:async';

import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream menu-pending.test.ts cases.
void main() {
  Future<void> flush() => Future<void>.delayed(Duration.zero);

  group('a menu item whose action returns a Promise', () {
    test('stays pending, and the menu open, until it resolves', () async {
      final save = Completer<void>();
      var calls = 0;
      final instance = menuPrimitive.create(
        SdkMenuOptions.declarative(
          id: 'save',
          items: const [MenuEntry('save', 'Save')],
          onAction: (_) {
            calls++;
            return save.future;
          },
        ),
      );
      addTearDown(instance.dispose);
      final c = instance.api.controller;
      instance.api.setOpen(true);
      instance.parts.item.resolve('save').press();
      await flush();
      expect(instance.parts.item.resolve('save').pending, isTrue);
      expect(c.open, isTrue);
      instance.parts.item.resolve('save').press();
      await flush();
      expect(calls, 1);
      save.complete();
      await flush();
      expect(instance.parts.item.resolve('save').pending, isFalse);
      expect(c.open, isFalse);
    });

    test(
      "a rejection keeps the menu open and puts the reason in the item's error",
      () async {
        final save = Completer<void>();
        final c = SdkMenuController([
          MenuEntry('save', 'Save', onSelect: (_) => save.future),
        ]);
        addTearDown(c.dispose);
        c.setOpen(true);
        final press = c.choose('save');
        save.completeError('offline');
        await press;
        expect(c.pending('save'), isFalse);
        expect(c.error('save'), 'offline');
        expect(c.open, isTrue);
      },
    );

    test(
      'resolving after the menu closed and reopened leaves it open',
      () async {
        final save = Completer<void>();
        final c = SdkMenuController(const [
          MenuEntry('save', 'Save'),
        ], onAction: (_) => save.future);
        addTearDown(c.dispose);
        c.setOpen(true);
        final press = c.choose('save');
        c.close();
        c.setOpen(true);
        save.complete();
        await press;
        expect(c.open, isTrue);
      },
    );

    test(
      'a prevented onSelect keeps the menu open after it resolves',
      () async {
        final save = Completer<void>();
        final c = SdkMenuController([
          MenuEntry(
            'save',
            'Save',
            onSelect: (selection) {
              selection.cancel();
              return save.future;
            },
          ),
        ]);
        addTearDown(c.dispose);
        c.setOpen(true);
        final press = c.choose('save');
        save.complete();
        await press;
        expect(c.open, isTrue);
      },
    );
  });

  group('a menu item that opens a popup', () {
    test(
      "closes the menu at once, since the popup's open() isn't a wait",
      () async {
        final rename = DialogController<Object?, Object?>();
        final c = SdkMenuController([
          MenuEntry('rename', 'Rename', onSelect: (_) => rename.open()),
        ]);
        addTearDown(c.dispose);
        c.setOpen(true);
        await c.choose('rename');
        expect(c.open, isFalse);
        expect(rename.isOpen, isTrue);
      },
    );
  });

  group('an item whose onSelect and onAction both return Promises', () {
    test('waits for both, and a late rejection keeps the menu open', () async {
      final select = Completer<void>();
      final action = Completer<void>();
      final c = SdkMenuController([
        MenuEntry('save', 'Save', onSelect: (_) => select.future),
      ], onAction: (_) => action.future);
      addTearDown(c.dispose);
      c.setOpen(true);
      final press = c.choose('save');
      select.complete();
      await flush();
      expect(c.open, isTrue);
      expect(c.pending('save'), isTrue);
      action.completeError('offline');
      await press;
      expect(c.pending('save'), isFalse);
      expect(c.error('save'), 'offline');
      expect(c.open, isTrue);
    });
  });
}
