import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream dialog.test.ts lifecycle cases.
void main() {
  test(
    'a pending open resolves with reason unmount when the dialog leaves',
    () async {
      final reasons = <PopupReason>[];
      final c = DialogController<Object?, Object?>(
        onOpenChange: (change) => reasons.add(change.reason),
      );
      final result = c.open()!;
      c.unmount();
      final settled = await result;
      expect(settled.reason, PopupReason.unmount);
      expect(settled.source, ChangeSource.programmatic);
      expect(reasons, [PopupReason.imperative]);
    },
  );

  test(
    'a cancelled signal closes the dialog once with reason imperative',
    () async {
      final reasons = <PopupReason>[];
      final c = DialogController<Object?, Object?>(
        onOpenChange: (change) => reasons.add(change.reason),
      );
      final signal = PopupOpenSignal();
      final result = c.open(signal: signal)!;
      expect(c.isOpen, isTrue);
      signal.cancel();
      expect(c.isOpen, isFalse);
      final settled = await result;
      expect(settled.reason, PopupReason.imperative);
      expect(settled.source, ChangeSource.programmatic);
      expect(reasons, [PopupReason.imperative, PopupReason.imperative]);
    },
  );

  test('an already cancelled signal never opens', () async {
    final c = DialogController<Object?, Object?>();
    final signal = PopupOpenSignal()..cancel();
    final settled = await c.open(signal: signal)!;
    expect(settled.reason, PopupReason.imperative);
    expect(c.isOpen, isFalse);
  });

  test('cancelling after the close does nothing', () async {
    final c = DialogController<Object?, Object?>();
    final signal = PopupOpenSignal();
    final result = c.open(signal: signal)!;
    c.close(reason: PopupReason.closePress);
    expect((await result).reason, PopupReason.closePress);
    c.open();
    signal.cancel();
    expect(c.isOpen, isTrue);
  });
}
