import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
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
