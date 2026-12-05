import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream popup.test.ts cases with a core counterpart.
/// Upstream `initialFocusPlan(opener)` maps onto
/// PopoverController.resolveInitialFocus, and `popupTriggerAttrs` onto
/// DialogController.triggerState.
void main() {
  group('initial focus', () {
    test('hover and an open from the start move no focus', () {
      final hover = PopoverController<void, void>(
        openOnHover: true,
        delay: Duration.zero,
      );
      hover.open(reason: PopupReason.triggerHover);
      expect(hover.resolveInitialFocus(PopoverFocus.auto), PopoverFocus.none);
      final initial = PopoverController<void, void>(initialOpen: true);
      expect(initial.resolveInitialFocus(PopoverFocus.auto), PopoverFocus.none);
    });

    test(
      'touch focuses the popup itself, so no on-screen keyboard appears',
      () {
        final c = PopoverController<void, void>();
        withChangeSource(
          ChangeSource.touch,
          () => c.open(reason: PopupReason.triggerPress),
        );
        expect(c.resolveInitialFocus(PopoverFocus.auto), PopoverFocus.content);
      },
    );

    test('everything else asks the component', () {
      for (final (source, reason) in [
        (ChangeSource.mouse, PopupReason.triggerPress),
        (ChangeSource.keyboard, PopupReason.triggerPress),
        (ChangeSource.programmatic, PopupReason.imperative),
      ]) {
        final c = PopoverController<void, void>();
        withChangeSource(source, () => c.open(reason: reason));
        expect(c.resolveInitialFocus(PopoverFocus.auto), PopoverFocus.auto);
        expect(c.resolveInitialFocus(PopoverFocus.none), PopoverFocus.none);
      }
    });
  });

  group('without a DOM', () {
    test('an open from the start is an initial open, which moves no focus', () {
      final c = PopoverController<void, void>(initialOpen: true);
      expect(c.isOpen, isTrue);
      expect(c.openingReason, isNull);
      expect(c.resolveInitialFocus(PopoverFocus.content), PopoverFocus.none);
    });

    test("trigger ARIA only points at the popup while it's mounted", () {
      final c = DialogController<void, void>();
      expect(c.triggerState('x').controls, isFalse);
      c.open();
      expect(c.triggerState('x').controls, isTrue);
      c.close();
      // Still mounted while its exit runs.
      c.syncTriggerPresentation(modal: true, exiting: true);
      expect(c.triggerState('x').controls, isTrue);
      c.syncTriggerPresentation(modal: true);
      expect(c.triggerState('x').controls, isFalse);
    });
  });
}
