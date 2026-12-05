import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Port of the pinned upstream menu-typeahead-reopen.test.ts case.
void main() {
  test('typing in a reopened menu starts a new search', () {
    final c = SdkMenuController(const [
      MenuEntry('squat', 'Goblet squat'),
      MenuEntry('row', 'Supported row'),
      MenuEntry('curl', 'Hammer curl'),
    ]);
    addTearDown(c.dispose);
    final now = DateTime(2026);
    c.triggerFrom('trigger');
    c.type('g', now: now);
    expect(c.active, 'squat');
    c.setOpen(false, reason: MenuReason.escape);
    c.triggerFrom('trigger');
    // Well inside the typeahead window: only the reopening resets the query.
    c.type('h', now: now.add(const Duration(milliseconds: 50)));
    expect(c.active, 'curl');
  });
}
