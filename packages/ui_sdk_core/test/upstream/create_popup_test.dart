import 'package:fake_async/fake_async.dart';
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream create-popup.test.ts cases for popups an app
/// writes with [popupPrimitive]. Focus movement and the dialog pattern check
/// are renderer concerns; these check what the popup's state and parts say.
typedef View =
    PrimitiveInstance<SdkPopupOptions, PopupState, PopupApi, PopupParts>;

void main() {
  View mount(PopupPreset preset, SdkPopupOptions options) {
    final view = popupPrimitive('own', preset).create(options);
    addTearDown(view.dispose);
    return view;
  }

  const popups = PopupTriggerProps(
    'popups',
    label: 'popups',
    payload: {'title': 'Popups'},
  );
  const focusLink = PopupTriggerProps(
    'focus',
    label: 'focus',
    payload: {'title': 'Focus'},
  );

  group('a link preview on the hoverCard preset', () {
    (View, List<PopupReason>) preview({
      Duration delay = const Duration(milliseconds: 50),
      void Function(Object?, PopupReason)? onPayloadChange,
    }) {
      final reasons = <PopupReason>[];
      final view = mount(
        hoverCardPreset,
        SdkPopupOptions(
          id: 'p',
          delay: delay,
          onOpenChange: (change) => reasons.add(change.reason),
          onPayloadChange: onPayloadChange,
        ),
      );
      return (view, reasons);
    }

    test('opens once the pointer has rested on a link for its delay', () {
      fakeAsync((async) {
        final (view, reasons) = preview(
          delay: const Duration(milliseconds: 500),
        );
        view.parts.trigger.resolve(popups).enter();
        async.elapse(const Duration(milliseconds: 100));
        expect(view.context.state.open, isFalse);
        async.elapse(const Duration(milliseconds: 500));
        expect(view.context.state.open, isTrue);
        expect(view.parts.trigger.resolve(popups).open, isTrue);
        expect(reasons, [PopupReason.triggerHover]);
      });
    });

    test('opens when keyboard focus reaches a link', () {
      fakeAsync((async) {
        final (view, reasons) = preview();
        view.parts.trigger.resolve(popups).focus();
        async.elapse(const Duration(milliseconds: 100));
        expect(view.context.state.open, isTrue);
        expect(reasons, [PopupReason.triggerFocus]);
      });
    });

    test('Escape closes it', () {
      fakeAsync((async) {
        final (view, reasons) = preview();
        view.parts.trigger.resolve(popups).focus();
        async.elapse(const Duration(milliseconds: 100));
        view.parts.content.resolve(null).escape();
        expect(view.context.state.open, isFalse);
        expect(reasons, [PopupReason.triggerFocus, PopupReason.escapeKey]);
      });
    });

    test('Escape on one the pointer opened closes it', () {
      fakeAsync((async) {
        final (view, _) = preview();
        view.parts.trigger.resolve(popups).enter();
        async.elapse(const Duration(milliseconds: 100));
        view.parts.content.resolve(null).escape();
        expect(view.context.state.open, isFalse);
      });
    });

    test('a press outside closes it', () {
      fakeAsync((async) {
        final (view, reasons) = preview();
        view.parts.trigger.resolve(popups).enter();
        async.elapse(const Duration(milliseconds: 100));
        view.parts.content.resolve(null).outsidePress();
        expect(view.context.state.open, isFalse);
        expect(reasons, [PopupReason.triggerHover, PopupReason.outsidePress]);
      });
    });

    test('Tab from the link keeps it open, and focus leaving it closes it', () {
      fakeAsync((async) {
        final (view, reasons) = preview();
        view.parts.trigger.resolve(popups).focus();
        async.elapse(const Duration(milliseconds: 100));
        view.parts.trigger.resolve(popups).blur();
        expect(view.context.state.open, isTrue);
        view.parts.content.resolve(null).focusLeave();
        expect(view.context.state.open, isFalse);
        expect(reasons, [PopupReason.triggerFocus, PopupReason.focusOut]);
      });
    });

    test(
      'each link hands the preview its page, and another link takes the open preview over',
      () {
        fakeAsync((async) {
          final payloads = <(Object?, PopupReason)>[];
          final (view, reasons) = preview(
            onPayloadChange: (page, reason) =>
                payloads.add(((page as Map)['title'], reason)),
          );
          view.parts.trigger.resolve(popups).enter();
          async.elapse(const Duration(milliseconds: 100));
          expect(view.context.state.payload, {'title': 'Popups'});
          view.parts.trigger.resolve(popups).leave();
          view.parts.trigger.resolve(focusLink).enter();
          expect(view.context.state.open, isTrue);
          expect(view.context.state.trigger, 'focus');
          expect(view.context.state.payload, {'title': 'Focus'});
          expect(view.parts.trigger.resolve(focusLink).open, isTrue);
          expect(view.parts.trigger.resolve(popups).open, isFalse);
          expect(payloads, [
            ('Popups', PopupReason.triggerHover),
            ('Focus', PopupReason.triggerHover),
          ]);
          // Taking over opens nothing new.
          expect(reasons, [PopupReason.triggerHover]);
        });
      },
    );
  });

  group('a popover on the popover preset', () {
    const share = PopupTriggerProps('share', label: 'Share');

    (View, List<PopupReason>) sharing([
      SdkPopupOptions options = const SdkPopupOptions(id: 's'),
    ]) {
      final reasons = <PopupReason>[];
      final view = mount(
        popoverPreset,
        SdkPopupOptions(
          id: options.id,
          open: options.open,
          modal: options.modal,
          openOnHover: options.openOnHover,
          delay: const Duration(milliseconds: 50),
          parent: options.parent,
          onOpenChange: (change) => reasons.add(change.reason),
        ),
      );
      return (view, reasons);
    }

    test('a modal one is marked modal', () {
      final (view, _) = sharing(
        const SdkPopupOptions(id: 's', modal: PopupModal.modal),
      );
      view.parts.trigger.resolve(share).press();
      expect(view.parts.content.resolve(null).ariaModal, isTrue);
      expect(view.parts.content.resolve(null).role, PopupRole.dialog);
    });

    test("one follows a modal option that changes while it's open", () {
      final view = mount(
        popoverPreset,
        const SdkPopupOptions(
          id: 's',
          defaultOpen: true,
          modal: PopupModal.modal,
        ),
      );
      expect(view.parts.content.resolve(null).ariaModal, isTrue);
      view.updateOptions(
        const SdkPopupOptions(
          id: 's',
          defaultOpen: true,
          modal: PopupModal.nonmodal,
        ),
      );
      expect(view.context.state.modal, PopupModal.nonmodal);
      expect(view.parts.content.resolve(null).ariaModal, isFalse);
    });

    test('a non-modal one is not marked modal', () {
      final (view, _) = sharing();
      view.parts.trigger.resolve(share).press();
      expect(view.parts.content.resolve(null).ariaModal, isFalse);
    });

    test('onOpenChange hears why it opened and closed each time', () {
      final (view, reasons) = sharing();
      final trigger = view.parts.trigger.resolve(share);
      trigger.press();
      trigger.press();
      trigger.press();
      view.parts.close.resolve(null).press();
      trigger.press();
      view.parts.content.resolve(null).escape();
      trigger.press();
      view.parts.content.resolve(null).outsidePress();
      view.api.setOpen(true);
      view.api.close();
      expect(reasons, [
        PopupReason.triggerPress,
        PopupReason.triggerPress,
        PopupReason.triggerPress,
        PopupReason.closePress,
        PopupReason.triggerPress,
        PopupReason.escapeKey,
        PopupReason.triggerPress,
        PopupReason.outsidePress,
        PopupReason.imperative,
        PopupReason.imperative,
      ]);
    });

    test('a controlled one opens only when its owner says', () {
      final (view, reasons) = sharing(
        const SdkPopupOptions(id: 's', open: false),
      );
      view.parts.trigger.resolve(share).press();
      expect(reasons, [PopupReason.triggerPress]);
      expect(view.context.state.open, isFalse);
    });

    test(
      'with openOnHover, resting the pointer opens it and a press keeps it open',
      () {
        fakeAsync((async) {
          final (view, _) = sharing(
            const SdkPopupOptions(id: 's', openOnHover: true),
          );
          view.parts.trigger.resolve(share).enter();
          async.elapse(const Duration(milliseconds: 100));
          expect(view.context.state.open, isTrue);
          view.parts.trigger.resolve(share).press();
          expect(view.context.state.open, isTrue);
          view.parts.trigger.resolve(share).leave();
          async.elapse(const Duration(seconds: 1));
          expect(view.context.state.open, isTrue);
        });
      },
    );

    test(
      'one the pointer opened closes when another opens by hover, unless that one is inside it',
      () {
        fakeAsync((async) {
          final (first, firstReasons) = sharing(
            const SdkPopupOptions(id: 'a', openOnHover: true),
          );
          final (second, _) = sharing(
            const SdkPopupOptions(id: 'b', openOnHover: true),
          );
          final (nested, _) = sharing(
            SdkPopupOptions(id: 'c', openOnHover: true, parent: first.api),
          );
          first.parts.trigger.resolve(share).enter();
          async.elapse(const Duration(milliseconds: 100));
          expect(first.context.state.open, isTrue);
          nested.parts.trigger.resolve(share).enter();
          async.elapse(const Duration(milliseconds: 100));
          expect(nested.context.state.open, isTrue);
          expect(first.context.state.open, isTrue);
          second.parts.trigger.resolve(share).enter();
          async.elapse(const Duration(milliseconds: 100));
          expect(second.context.state.open, isTrue);
          expect(first.context.state.open, isFalse);
          expect(nested.context.state.open, isFalse);
          expect(firstReasons, [
            PopupReason.triggerHover,
            PopupReason.triggerHover,
          ]);
        });
      },
    );
  });

  test(
    'tooltips describe their trigger, and the next opens at once while one is open, closing it',
    () {
      fakeAsync((async) {
        View tip(String id) => mount(
          tooltipPreset,
          SdkPopupOptions(id: id, delay: const Duration(milliseconds: 50)),
        );
        final first = tip('bold'), second = tip('italic');
        const bold = PopupTriggerProps('bold-trigger');
        const italic = PopupTriggerProps('italic-trigger');
        expect(
          first.parts.trigger.resolve(bold).describedBy,
          first.parts.content.resolve(null).id,
        );
        first.parts.trigger.resolve(bold).enter();
        async.elapse(const Duration(milliseconds: 100));
        expect(first.context.state.open, isTrue);
        second.parts.trigger.resolve(italic).enter();
        expect(second.context.state.open, isTrue);
        expect(first.context.state.open, isFalse);
      });
    },
  );
}
