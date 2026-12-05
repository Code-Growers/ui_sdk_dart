import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Port of the pinned upstream menu-data.test.ts item type check. Upstream's
/// `item` is [MenuEntryKind.action] and its `radio-group` is a group of
/// [MenuEntryKind.radio] entries. The per-renderer field checks read the
/// TypeScript renderers' source and have no Dart counterpart.
void main() {
  group('data menu renderers', () {
    test("the core's item types are all known", () {
      expect(MenuEntryKind.values.map((kind) => kind.name).toSet(), {
        'action',
        'checkbox',
        'group',
        'radio',
        'separator',
        'submenu',
      });
    });
  });
}
