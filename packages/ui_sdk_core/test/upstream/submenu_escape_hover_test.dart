import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Port of the pinned upstream submenu-escape-hover.test.ts case. Dart
/// submenus are levels of one controller's path, so the submenu's open state
/// is whether its id is on [SdkMenuController.path].
void main() {
  test(
    'a submenu opened by a click and closed with Escape before the hover delay ends stays closed',
    () async {
      final reasons = <String>[];
      final c = SdkMenuController(
        const [
          MenuEntry('undo', 'Undo'),
          MenuEntry(
            'find',
            'Find',
            kind: MenuEntryKind.submenu,
            children: [MenuEntry('find-item', 'Find…')],
          ),
        ],
        hoverDelay: const Duration(milliseconds: 30),
        onOpenChange: (change) =>
            reasons.add('${change.value} ${change.reason.name}'),
      );
      addTearDown(c.dispose);
      c.triggerFrom('trigger');
      c.hover('find');
      expect(c.path, isEmpty);
      expect(c.enter('find'), isTrue);
      expect(c.back(), isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(c.path, isEmpty);
      expect(c.open, isTrue);
      expect(reasons, ['true trigger']);
    },
  );
}
