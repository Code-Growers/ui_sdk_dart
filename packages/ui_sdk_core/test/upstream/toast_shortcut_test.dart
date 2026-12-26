import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream toast-attention.test.ts cases for a shortcut
/// that several regions share. The renderers test the focus it moves.
void main() {
  ({Toaster toaster, ToastShortcutRegion region, void Function(bool) focus})
  mount({String? shortcut = 'F6'}) {
    final toaster = Toaster();
    var focused = false;
    final region = ToastShortcutRegion(
      keys: () => shortcut,
      newest: () => toaster.entries.firstOrNull?.order,
      focused: () => focused,
    )..attach();
    addTearDown(region.detach);
    return (
      toaster: toaster,
      region: region,
      focus: (value) => focused = value,
    );
  }

  bool takes(ToastShortcutRegion region, String key) =>
      region.takes(ShortcutPress(key), apple: false);

  for (final last in [false, true]) {
    test('a shortcut two regions share goes to the newest toast, in the region '
        'bound ${last ? 'last' : 'first'}', () {
      final first = mount(), second = mount();
      final (older, newer) = last ? (first, second) : (second, first);
      older.toaster.show('Saved');
      newer.toaster.show('Deleted');
      expect(takes(newer.region, 'F6'), isTrue);
      expect(takes(older.region, 'F6'), isFalse);
      // With no toasts left, the key goes to the other region.
      newer.toaster.dismissAll();
      expect(takes(newer.region, 'F6'), isFalse);
      expect(takes(older.region, 'F6'), isTrue);
    });
  }

  test('a shared shortcut pressed inside a region stays with it', () {
    final first = mount(), second = mount();
    first.toaster.show('Saved');
    second.toaster.show('Deleted');
    first.focus(true);
    expect(takes(first.region, 'F6'), isTrue);
    expect(takes(second.region, 'F6'), isFalse);
  });

  test("a region's own shortcut ignores newer toasts elsewhere", () {
    final own = mount(shortcut: 'F8'), none = mount(shortcut: null);
    final other = mount();
    own.toaster.show('Saved');
    other.toaster.show('Deleted');
    none.toaster.show('Newest');
    expect(takes(own.region, 'F8'), isTrue);
    expect(takes(other.region, 'F8'), isFalse);
    expect(takes(other.region, 'F6'), isTrue);
  });

  test('keys written differently are shared, and alternatives are not', () {
    final first = mount(shortcut: 'F6 F8'), second = mount(shortcut: 'f6');
    first.toaster.show('Saved');
    second.toaster.show('Deleted');
    expect(takes(second.region, 'F6'), isTrue);
    expect(takes(first.region, 'F6'), isFalse);
    expect(takes(first.region, 'F8'), isTrue);
  });
}
