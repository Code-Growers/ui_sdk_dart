import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'trigger_menu_test.dart' show FakeEditor;

/// Ports of the pinned upstream trigger-menu-status-option.test.ts cases.
///
/// Dart has no `status` option: an owner reports the status of the request it
/// runs through [TriggerMenuController.syncOptions], which the menu follows at
/// once, as upstream now follows its option.
void main() {
  ({FakeEditor editor, TriggerMenuController menu, void Function(bool) status})
  loading() {
    final editor = FakeEditor();
    var status = AsyncOptionsStatus.loading;
    late final TriggerMenuController menu;
    menu = TriggerMenuController.withEditor(
      editor.adapter,
      const [
        TriggerDefinition(
          '@',
          items: [SelectOption('Ada', 'Ada'), SelectOption('Alan', 'Alan')],
        ),
      ],
      // The owner's request for each query finds nothing.
      onQueryChange: (match, _) =>
          menu.syncOptions(match, const [], status: status),
    );
    addTearDown(menu.dispose);
    editor.type('@z');
    return (
      editor: editor,
      menu: menu,
      status: (isLoading) {
        status = isLoading
            ? AsyncOptionsStatus.loading
            : AsyncOptionsStatus.idle;
        menu.syncOptions(menu.match!, const [], status: status);
      },
    );
  }

  test(
    'a menu loading with nothing matching closes once the status option is idle',
    () {
      final (editor: _, :menu, :status) = loading();
      expect(menu.open, isTrue);
      status(false);
      expect(menu.open, isFalse);
    },
  );

  test(
    'a menu with nothing matching opens once the status option is loading',
    () {
      final (:editor, :menu, :status) = loading();
      status(false);
      editor.type('x');
      expect(menu.open, isFalse);
      status(true);
      expect(menu.open, isTrue);
    },
  );
}
