import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'trigger_menu_test.dart' show FakeEditor;

/// Ports of the pinned upstream trigger-menu-controlled-status.test.ts case.
void main() {
  test(
    'a menu with open controlled says nothing about suggestions as it closes',
    () {
      final editor = FakeEditor();
      final requested = <bool>[];
      final c = TriggerMenuController.withEditor(
        editor.adapter,
        const [
          TriggerDefinition(
            '@',
            items: [
              SelectOption('Ada', 'Ada'),
              SelectOption('Alan', 'Alan'),
              SelectOption('Bob', 'Bob'),
            ],
          ),
        ],
        controlledOpen: false,
        onOpenChange: (change) => requested.add(change.value),
      );
      editor.type('@a');
      c.syncOpen(true);
      expect(c.open, isTrue);
      editor.moveCaret(0);
      c.syncOpen(false);
      expect(requested, [true, false]);
      expect(c.open, isFalse);
      // Dart has no suggestion-count announcer; only a pending insertion is
      // announced, and nothing is pending here.
      expect(c.announcePending, isFalse);
      c.dispose();
    },
  );
}
