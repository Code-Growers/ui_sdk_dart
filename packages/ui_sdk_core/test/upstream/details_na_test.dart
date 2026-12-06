import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of upstream details.test.ts cases once listed as N/A.
void main() {
  test(
    'closing a menu with a key closes its open submenu with the same source',
    () {
      final sources = <ChangeSource>[];
      final root = SdkMenuController(
        const [
          MenuEntry(
            'share',
            'Share',
            kind: MenuEntryKind.submenu,
            children: [MenuEntry('email', 'Email')],
          ),
        ],
        // A Dart submenu is a level of its root menu: its own close is asked
        // through onSubmenuClose, in the source of the change that closes it.
        onSubmenuClose: (_, _) => sources.add(currentChangeSource),
        onOpenChange: (change) => sources.add(change.source),
      );
      addTearDown(root.dispose);
      withChangeSource(ChangeSource.keyboard, () {
        root.setOpen(true, reason: MenuReason.trigger);
        root.enter('share');
      });
      sources.clear();
      expect(root.path, ['share']);
      withChangeSource(
        ChangeSource.keyboard,
        () => root.setOpen(false, reason: MenuReason.escape),
      );
      expect(root.open, isFalse);
      expect(sources, [ChangeSource.keyboard, ChangeSource.keyboard]);
    },
  );

  test('isDismissal groups the reasons that dismiss a layer', () {
    for (final reason in [
      PopupReason.escapeKey,
      PopupReason.outsidePress,
      PopupReason.focusOut,
      PopupReason.windowBlur,
      PopupReason.back,
      PopupReason.swipe,
    ]) {
      expect(isDismissal(reason), isTrue, reason: '$reason');
    }
    for (final reason in [
      PopupReason.triggerPress,
      PopupReason.closePress,
      PopupReason.itemPress,
      PopupReason.imperative,
      PopupReason.action,
    ]) {
      expect(isDismissal(reason), isFalse, reason: '$reason');
    }
  });
}
