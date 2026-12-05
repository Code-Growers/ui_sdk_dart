import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream popover.test.ts cases.
void main() {
  group('arrow', () {
    test("points at the anchor's center", () {
      final arrow = placePopupArrow(
        anchor: (x: 100, y: 0, width: 60, height: 30),
        popup: (x: 50, y: 40, width: 200, height: 100),
        side: PopupSide.bottom,
        length: 12,
      );
      expect((arrow.offset, arrow.clamped), (74, false));
    });

    test('stops short of the corners and says so', () {
      final arrow = placePopupArrow(
        anchor: (x: 0, y: 0, width: 10, height: 30),
        popup: (x: 40, y: 40, width: 200, height: 100),
        side: PopupSide.bottom,
        length: 12,
      );
      expect((arrow.offset, arrow.clamped), (6, true));
    });

    test('runs along the vertical edge for side placements', () {
      final arrow = placePopupArrow(
        anchor: (x: 0, y: 100, width: 30, height: 40),
        popup: (x: 40, y: 60, width: 200, height: 100),
        side: PopupSide.right,
        length: 12,
      );
      expect(arrow.offset, 54);
    });
  });

  group('hover bridge', () {
    const trigger = (x: 100.0, y: 0.0, width: 60.0, height: 30.0);
    const popup = (x: 50.0, y: 38.0, width: 200.0, height: 162.0);
    bool Function(double, double) bridge(AnchorBox to) =>
        popupBridgeBetween(trigger, to);

    test('covers the gap between the trigger and the popup', () {
      expect(bridge(popup)(130, 34), isTrue);
    });

    test('covers a path that leaves the trigger sideways toward the popup', () {
      expect(bridge(popup)(85, 25), isTrue);
    });

    test('excludes anything beside the trigger away from the popup', () {
      expect(bridge(popup)(40, 15), isFalse);
      expect(bridge(popup)(130, -10), isFalse);
    });

    test('works for popups above the trigger', () {
      const above = (x: 50.0, y: -200.0, width: 200.0, height: 192.0);
      expect(bridge(above)(130, -4), isTrue);
      expect(bridge(above)(130, 40), isFalse);
    });

    test('a bridge started with the trigger keeps a sideways exit', () {
      final crossing = PopupHoverBridge()
        ..start((x: 100, y: 25), null, trigger);
      expect(
        crossing.move((x: 85, y: 25), popup, horizontal: false, onRest: () {}),
        isTrue,
      );
      expect(
        crossing.move((x: 40, y: 15), popup, horizontal: false, onRest: () {}),
        isFalse,
      );
      crossing.stop();
    });
  });

  group('state', () {
    test(
      'before its parts bind, a popover is named by its trigger and described by nothing',
      () {
        final instance = popoverPrimitive.create(
          const SdkPopoverOptions.declarative(id: 'p', defaultOpen: true),
        );
        addTearDown(instance.dispose);
        final content = instance.parts.content.resolve(null);
        expect(content.describedBy, isNull);
        expect(content.labelledBy, 'p-trigger');
      },
    );

    test('only modal popovers are marked modal', () {
      PopoverApi api(SdkPopoverOptions options) {
        final instance = popoverPrimitive.create(options);
        addTearDown(instance.dispose);
        return instance.api;
      }

      expect(
        api(
          const SdkPopoverOptions.declarative(id: 'p', defaultOpen: true),
        ).modal,
        isFalse,
      );
      expect(
        api(
          const SdkPopoverOptions.declarative(
            id: 'p',
            defaultOpen: true,
            modal: true,
          ),
        ).modal,
        isTrue,
      );
      expect(
        api(
          const SdkPopoverOptions.declarative(
            id: 'p',
            defaultOpen: true,
            trapFocus: true,
          ),
        ).modal,
        isFalse,
      );
    });

    test('a cancelled change keeps the popover closed', () {
      final instance = popoverPrimitive.create(
        SdkPopoverOptions.declarative(
          id: 'p',
          onOpenChange: (change) => change.cancel(),
        ),
      );
      addTearDown(instance.dispose);
      expect(instance.api.open(), isNull);
      expect(instance.api.isOpen, isFalse);
      expect(instance.context.state, isFalse);
    });

    test('a controlled popover reports changes without applying them', () {
      final changes = <bool>[];
      final instance = popoverPrimitive.create(
        SdkPopoverOptions.declarative(
          id: 'p',
          open: false,
          onOpenChange: (change) => changes.add(change.value),
        ),
      );
      addTearDown(instance.dispose);
      instance.api.open();
      expect(changes, [true]);
      expect(instance.api.isOpen, isFalse);
    });

    test(
      "a trigger that takes over an open popover anchors it instead of the controller's anchor",
      () {
        final c = PopoverController<Object?, Object?>();
        c.pressFrom('a');
        c.close();
        const point = (x: 10.0, y: 20.0, width: 0.0, height: 0.0);
        c.open(anchor: point);
        expect(c.anchor, point);
        c.pressFrom('b', payload: 'row b');
        expect(c.isOpen, isTrue);
        expect(c.activeTrigger, 'b');
        expect(c.payload, 'row b');
        expect(c.anchor, isNot(point));
      },
    );

    test(
      "a controller's new payload on the open popover moves it to the anchor passed with it",
      () {
        final c = PopoverController<Object?, Object?>();
        const first = (x: 10.0, y: 20.0, width: 0.0, height: 0.0);
        c.open(payload: 'row a', anchor: first);
        c.open(payload: 'row a', anchor: (x: 0, y: 0, width: 0, height: 0));
        expect(c.anchor, first);
        const second = (x: 10.0, y: 60.0, width: 0.0, height: 0.0);
        c.open(payload: 'row b', anchor: second);
        expect(c.anchor, second);
        c.open(payload: 'row c');
        expect(c.anchor, second);
        c.close();
      },
    );
  });

  group('shortcut', () {
    test(
      'the shortcut part shows the keys in neutral names until the client binds',
      () {
        final instance = tooltipPrimitive.create(
          const SdkPopoverOptions.declarative(id: 'p', shortcut: 'mod+i'),
        );
        addTearDown(instance.dispose);
        final shortcut = instance.parts.shortcut.resolve(null).shortcut!;
        expect(formatShortcut(shortcut, apple: false), '\u2066Ctrl+I\u2069');
      },
    );

    test('a shortcut part without a shortcut is empty', () {
      final instance = popoverPrimitive.create(
        const SdkPopoverOptions.declarative(id: 'p'),
      );
      addTearDown(instance.dispose);
      expect(instance.parts.shortcut.resolve(null).shortcut, isNull);
    });
  });
}
