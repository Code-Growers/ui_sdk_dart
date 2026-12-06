import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Port of upstream select-scroll-arrows.test.ts. Upstream binds the arrows
/// to the DOM in core; in Dart the primitive gives each arrow its direction
/// and the list it scrolls, and the renderers hide, show and scroll
/// (jaspr/select_scroll_arrow_browser_test.dart,
/// flutter/select_scroll_arrow_test.dart).
void main() {
  test(
    'the arrows show only toward where the list can scroll, and scroll it while hovered',
    () {
      final instance = selectPrimitive.create(
        SdkSelectOptions.declarative(
          id: 's',
          items: [for (var i = 0; i < 20; i++) SelectOption('$i', 'Item $i')],
        ),
      );
      addTearDown(instance.dispose);
      final up = instance.parts.scrollUpArrow.resolve(null);
      final down = instance.parts.scrollDownArrow.resolve(null);
      expect(up.direction, -1);
      expect(down.direction, 1);
      expect(up.listId, instance.parts.list.resolve(null).id);
      expect(down.listId, up.listId);
      expect(up.open, isFalse);
      instance.parts.trigger.resolve(null).press();
      expect(instance.parts.scrollDownArrow.resolve(null).open, isTrue);
    },
  );
}
