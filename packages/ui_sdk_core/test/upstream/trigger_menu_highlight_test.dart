import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'trigger_menu_test.dart' show FakeEditor;

/// Ports of the pinned upstream trigger-menu-highlight.test.ts cases.
void main() {
  final items = [
    for (var i = 1; i <= 100; i++) SelectOption('item-$i', 'Item $i'),
  ];

  ({FakeEditor editor, TriggerMenuController menu, List<(String?, int)> heard})
  setup() {
    final editor = FakeEditor();
    final heard = <(String?, int)>[];
    final menu = TriggerMenuController.withEditor(editor.adapter, [
      TriggerDefinition('@', items: items),
    ], onHighlight: (value, index) => heard.add((value, index)));
    addTearDown(menu.dispose);
    return (editor: editor, menu: menu, heard: heard);
  }

  test(
    'onHighlight reports the first match once the menu opens, with its index',
    () {
      final (:editor, menu: _, :heard) = setup();
      editor.type('@');
      expect(heard.last, ('item-1', 0));
    },
  );

  test(
    "onHighlight reports each arrow key with the item's index among the visible items and the key's event",
    () {
      final (:editor, :menu, :heard) = setup();
      editor.type('@10');
      expect(heard.last, ('item-10', 0));
      menu.move(1);
      expect(heard.last, ('item-100', 1));
      menu.move(-1);
      expect(heard.last, ('item-10', 0));
    },
  );

  test(
    'ArrowUp from the first item wraps to the last, and onHighlight reports its index in the whole list',
    () {
      final (:editor, :menu, :heard) = setup();
      editor.type('@');
      menu.move(-1);
      expect(heard.last, ('item-100', 99));
    },
  );

  // Dart renders every matching row, so an item reads its place among the
  // matching items from its slot rather than from an `index` the view passes.
  test(
    "an item placed by index says its place in the whole list, and the list's size follows the query",
    () {
      final editor = TokenInputController();
      final instance = triggerMenuPrimitive.create(
        SdkTriggerMenuOptions.declarative(
          id: 'menu',
          editor: editor,
          triggers: [TriggerDefinition('@', items: items)],
        ),
      );
      addTearDown(instance.dispose);
      editor.insert([const TokenText('@')]);
      final row = instance.parts.item.resolve('item-50');
      expect((row.index, row.count), (49, 100));
      editor.insert([const TokenText('50')]);
      final narrowed = instance.parts.item.resolve('item-50');
      expect((narrowed.index, narrowed.count), (0, 1));
    },
  );

  test('an item without an index leaves its position to the list', () {
    final editor = TokenInputController();
    final instance = triggerMenuPrimitive.create(
      SdkTriggerMenuOptions.declarative(
        id: 'menu',
        editor: editor,
        triggers: const [TriggerDefinition('@')],
      ),
    );
    addTearDown(instance.dispose);
    editor.insert([const TokenText('@')]);
    final row = instance.parts.item.resolve('ada');
    expect((row.index, row.count), (-1, 0));
  });
}
