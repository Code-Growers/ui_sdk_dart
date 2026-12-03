import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('a trigger press closes a popup opened without a trigger', () async {
    for (final c in <DialogController<String, int>>[
      DialogController(),
      PopoverController(),
    ]) {
      final result = c.open(payload: 'first');
      c.pressFrom('trigger', payload: 'other');
      expect(c.isOpen, isFalse);
      expect((await result!).reason, PopupReason.triggerPress);
      expect(c.payload, 'first');
      c.unmount();
    }
  });

  test(
    'hover and press handovers move the anchor before proposing its payload',
    () async {
      late PopoverController<String, int> c;
      final attempts = <(Object?, String?)>[];
      c = PopoverController(
        openOnHover: true,
        onPayloadChange: (e) {
          attempts.add((c.activeTrigger, e.value));
          if (e.value == 'refused') e.cancel();
        },
      );
      c.pressFrom('first', payload: 'first');
      final session = c.open();
      final frame = <(Object?, String?, bool)>[];
      c.addListener(
        () => frame.add((c.activeTrigger, c.payload, c.openedByHover)),
      );
      c.enterFrom('second', payload: 'refused');
      c.pressFrom('third', payload: 'accepted');
      expect(frame, [('second', 'first', true), ('third', 'accepted', false)]);
      expect(attempts, [
        ('first', 'first'),
        ('second', 'refused'),
        ('third', 'accepted'),
      ]);
      expect(c.open(), same(session));
      c.close(value: 7);
      expect((await session!).value, 7);
      c.unmount();
    },
  );

  test(
    'hover takeover respects focused content, pinned peers and a controlled opening',
    () {
      final peers = PopupHoverPeers<String>();
      final first = PopoverController<void, void>(openOnHover: true);
      final second = PopoverController<void, void>(
        openOnHover: true,
        controlledOpen: false,
      );
      bool focusInside = true;
      first.addListener(
        () => peers.update(
          first,
          anchor: first.activeTrigger as String?,
          containsAnchorOrFocus: (_) => focusInside,
        ),
      );
      second.addListener(
        () => peers.update(
          second,
          anchor: second.activeTrigger as String?,
          containsAnchorOrFocus: (_) => false,
        ),
      );
      first.prepareTrigger('first');
      first.open(reason: PopupReason.triggerHover);
      second.prepareTrigger('second');
      second.open(reason: PopupReason.triggerHover);
      expect(second.openedByHover, isFalse);
      second.syncOpen(true);
      expect(second.openedByHover, isTrue);
      expect(first.isOpen, isTrue);
      focusInside = false;
      first.press();
      expect(first.openedByHover, isFalse);
      second.enterFrom('other');
      expect(first.isOpen, isTrue);
      first.enterFrom('detached');
      expect(first.openedByHover, isTrue);
      second.syncOpen(false);
      second.open(reason: PopupReason.triggerHover);
      second.syncOpen(true);
      expect(first.isOpen, isFalse);
      first.unmount();
      second.unmount();
    },
  );

  test('automatic presentation falls back to popover on the server', () {
    expect(matchesSheet(), isFalse);
    expect(PopupPresentation.auto.resolvesToSheet, isFalse);
    expect(PopupPresentation.sheet.resolvesToSheet, isTrue);
  }, testOn: 'vm');

  test(
    'controlled popup retains its detached anchor until the owner closes it',
    () async {
      final c = PopoverController<String, int>(controlledOpen: false);
      c.pressFrom('second', payload: 'item');
      expect(c.isOpen, false);
      c.syncOpen(true);
      expect(c.activeTrigger, 'second');
      expect(c.payload, 'item');
      final result = c.open();
      c.close(value: 2);
      expect(c.activeTrigger, 'second');
      c.syncOpen(false);
      expect(c.activeTrigger, isNull);
      expect((await result!).value, 2);
    },
  );

  test('placement flips to the side with room and respects RTL start', () {
    const anchor = (x: 80.0, y: 85.0, width: 12.0, height: 10.0),
        viewport = (x: 0.0, y: 0.0, width: 100.0, height: 100.0);
    final pos = placePopup(
      anchor,
      width: 30,
      height: 20,
      viewport: viewport,
      align: PopupAlign.start,
      rtl: true,
    );
    expect(pos, (x: 62.0, y: 61.0, side: PopupSide.top));
    expect(
      placePopup(
        anchor,
        width: 30,
        height: 20,
        viewport: viewport,
        align: PopupAlign.start,
      ).x,
      66,
    );
  });
  test(
    'hover can be canceled, pinned by press, and resolves a close result',
    () async {
      final c = PopoverController<String, int>(
        openOnHover: true,
        delay: Duration.zero,
        closeDelay: Duration.zero,
      );
      c.enterTrigger(payload: 'first');
      c.leave();
      await Future<void>.delayed(Duration.zero);
      expect(c.isOpen, isFalse);
      c.enterTrigger(payload: 'second');
      await Future<void>.delayed(Duration.zero);
      expect(c.payload, 'second');
      c.press();
      c.leave();
      await Future<void>.delayed(Duration.zero);
      expect(c.isOpen, isTrue);
      final result = c.open();
      c.close(value: 7);
      expect((await result!).value, 7);
    },
  );
  test('focus out can be refused and payload changes vetoed', () {
    final c = PopoverController<String, int>(
      dismissible: false,
      onPayloadChange: (e) {
        if (e.value == 'invalid') e.cancel();
      },
    );
    c.open(payload: 'a');
    c.setPayload('invalid');
    expect(c.payload, 'a');
    expect(c.close(reason: PopupReason.focusOut), isFalse);
    c.unmount();
  });
}
