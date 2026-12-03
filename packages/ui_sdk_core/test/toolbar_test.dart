import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test(
    'toolbar replacement preserves surviving focus and edits and releases old sources',
    () {
      final old = ToggleGroupController(const [ToggleItem('old', 'Old')]);
      final next = ToggleGroupController(const [ToggleItem('new', 'New')]);
      const edit = ToolbarItem.input('query', 'Query');
      final toolbar = ToolbarController([old.asToolbarGroup('Format'), edit]);
      var notifications = 0;
      void listener() => notifications++;
      toolbar.addListener(listener);
      toolbar.input('query', 'saved');
      toolbar.focus('query');
      toolbar.replaceParts([edit, next.asToolbarGroup('Format')]);
      expect(toolbar.text('query'), 'saved');
      expect(toolbar.active, 'query');
      expect(toolbar.key('query', 'ArrowRight'), isTrue);
      expect(toolbar.active, 'new');
      final before = notifications;
      expect(() => toolbar.replaceParts([edit, edit]), throwsArgumentError);
      old.press('old');
      expect(notifications, before);
      next.press('new');
      expect(notifications, greaterThan(before));
      toolbar.replaceParts([edit]);
      expect(toolbar.active, 'query');
      toolbar.removeListener(listener);
      old.dispose();
      next.dispose();
    },
  );

  test(
    'grouped toggles share toolbar focus and multiline inputs retain vertical arrows at their boundary',
    () {
      final group = ToggleGroupController(const [
        ToggleItem('bold', 'Bold'),
        ToggleItem('italic', 'Italic'),
      ], multiple: true);
      final toolbar = ToolbarController([
        const ToolbarItem.input(
          'edit',
          'Edit',
          multiline: true,
          initial: 'first\nsecond',
        ),
        group.asToolbarGroup('Format'),
      ], vertical: true);
      expect(
        toolbar.key(
          'edit',
          'ArrowDown',
          selection: (start: 0, end: 0, length: 12),
        ),
        false,
      );
      expect(
        toolbar.key(
          'edit',
          'ArrowDown',
          selection: (start: 12, end: 12, length: 12),
        ),
        false,
      );
      expect(toolbar.active, 'edit');
      toolbar.focus('bold');
      var notified = 0;
      void listener() {
        notified++;
      }

      toolbar.addListener(listener);
      toolbar.activate('bold');
      expect(group.pressed('bold'), true);
      expect(notified, greaterThan(0));
      toolbar.removeListener(listener);
      final before = notified;
      group.press('italic');
      expect(notified, before);
      group.dispose();
    },
  );

  test('disabled groups remain discoverable and suppress actions', () {
    var presses = 0;
    final c = ToolbarController([
      ToolbarGroup('Group', [
        ToolbarItem.button('x', 'X', onActivate: () => presses++),
        const ToolbarItem.button('y', 'Y', focusableWhenDisabled: false),
      ], disabled: true),
      const ToolbarItem.input('filter', 'Filter'),
    ]);
    expect(c.active, 'filter');
    c.key('filter', 'ArrowRight');
    expect(c.active, 'x');
    expect(c.activate('x'), isFalse);
    expect(presses, 0);
    expect(c.focusable('y'), isFalse);
    c.key('x', 'ArrowRight');
    expect(c.active, 'filter');
    expect(c.caretAtEnd, true);
  });
  test(
    'text keeps selection, home and arrows until the appropriate boundary',
    () {
      final c = ToolbarController([
        const ToolbarItem.input('f', 'Filter'),
        const ToolbarItem.button('b', 'Bold'),
      ]);
      expect(
        c.key(
          'f',
          'ArrowLeft',
          rtl: true,
          selection: (start: 1, end: 1, length: 3),
        ),
        isFalse,
      );
      expect(
        c.key('f', 'Home', selection: (start: 3, end: 3, length: 3)),
        isFalse,
      );
      expect(
        c.key('f', 'ArrowRight', selection: (start: 0, end: 3, length: 3)),
        isFalse,
      );
      expect(
        c.key(
          'f',
          'ArrowLeft',
          rtl: true,
          selection: (start: 3, end: 3, length: 3),
        ),
        isTrue,
      );
      expect(c.active, 'b');
      expect(c.key('b', 'ArrowRight', modified: true), isFalse);
    },
  );
}
