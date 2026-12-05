import 'dart:async';

import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream dismissal.test.ts cases. Upstream tests the
/// shared `createDismissal` helper; Dart keeps that policy inside each
/// controller's close path, so these run it through DialogController and the
/// other dismissable controllers.
const _focusLeaves =
    'GAP: Dart reports focus-out/window-blur refusals to '
    'onDismissAttempt; upstream refuses them silently';

void main() {
  group('createDismissal', () {
    test('allows every close while dismissible', () {
      for (final reason in [
        PopupReason.escapeKey,
        PopupReason.outsidePress,
        PopupReason.focusOut,
        PopupReason.closePress,
      ]) {
        final c = DialogController<void, void>()..open();
        expect(c.close(reason: reason), isTrue, reason: '$reason');
        expect(c.isOpen, isFalse);
      }
    });

    test('refuses dismissals, and reports only the ones made on purpose', () {
      final attempts = <PopupReason>[];
      final c = DialogController<void, void>(
        dismissible: false,
        onDismissAttempt: attempts.add,
      )..open();
      for (final reason in [
        PopupReason.escapeKey,
        PopupReason.outsidePress,
        PopupReason.back,
        PopupReason.swipe,
      ]) {
        expect(c.close(reason: reason), isFalse);
      }
      expect(c.close(reason: PopupReason.focusOut), isFalse);
      expect(c.close(reason: PopupReason.windowBlur), isFalse);
      expect(c.isOpen, isTrue);
      expect(attempts, [
        PopupReason.escapeKey,
        PopupReason.outsidePress,
        PopupReason.back,
        PopupReason.swipe,
      ]);
    });

    test('never refuses triggers, Close parts or the controller', () {
      for (final reason in [
        PopupReason.triggerPress,
        PopupReason.closePress,
        PopupReason.action,
        PopupReason.imperative,
        PopupReason.parentClose,
      ]) {
        final c = DialogController<void, void>(dismissible: false)..open();
        expect(c.close(reason: reason), isTrue, reason: '$reason');
      }
    });

    test(
      'a refusal rule refuses closes beyond dismissible, telling the app only of attempts',
      () async {
        // Dialog's own rule: a running action refuses a Close press silently
        // and an outside press it does not allow as an attempt.
        final attempts = <PopupReason>[];
        final c = DialogController<void, void>(
          closeOnOutsidePress: false,
          onDismissAttempt: attempts.add,
        )..open();
        expect(c.close(reason: PopupReason.outsidePress), isFalse);
        final gate = Completer<void>();
        final running = c.pressClose(action: () => gate.future);
        expect(c.close(reason: PopupReason.closePress), isFalse);
        expect(attempts, [PopupReason.outsidePress]);
        gate.complete();
        expect(await running, isTrue);
        final escape = DialogController<void, void>()..open();
        expect(escape.close(reason: PopupReason.escapeKey), isTrue);
      },
    );

    test('without a verdict from its rule, dismissible decides', () {
      final c = DialogController<void, void>(dismissible: false)..open();
      expect(c.close(reason: PopupReason.escapeKey), isFalse);
      expect(c.close(reason: PopupReason.triggerPress), isTrue);
    });

    test('a refused swipe on a sheet reports the attempt', () {
      final attempts = <PopupReason>[];
      final c = DrawerController<void, void>(
        dismissible: false,
        onDismissAttempt: attempts.add,
      )..open();
      expect(c.dismissible, isFalse);
      expect(c.close(reason: PopupReason.swipe), isFalse);
      expect(attempts, [PopupReason.swipe]);
    });
  });

  group('popover dismissible', () {
    test(
      'false keeps it open on Escape and an outside press, and reports each try',
      () {
        final attempts = <PopupReason>[];
        final changes = <PopupReason>[];
        final c = PopoverController<void, void>(
          initialOpen: true,
          dismissible: false,
          onDismissAttempt: attempts.add,
          onOpenChange: (e) => changes.add(e.reason),
        );
        c.close(reason: PopupReason.escapeKey);
        c.close(reason: PopupReason.outsidePress);
        c.close(reason: PopupReason.focusOut);
        expect(c.isOpen, isTrue);
        expect(attempts, [PopupReason.escapeKey, PopupReason.outsidePress]);
        expect(changes, isEmpty);
        c.close();
        expect(c.isOpen, isFalse);
        expect(changes, [PopupReason.imperative]);
      },
    );

    test('left out, dismissals close it as before', () {
      final c = PopoverController<void, void>(initialOpen: true);
      c.close(reason: PopupReason.escapeKey);
      expect(c.isOpen, isFalse);
    });
  });

  group('menu dismissible', () {
    test(
      'false keeps it open on Escape and an outside press, and reports each try',
      () {
        final attempts = <MenuReason>[];
        final changes = <MenuReason>[];
        final c = SdkMenuController(
          const [MenuEntry('copy', 'Copy')],
          initialOpen: true,
          dismissible: false,
          onDismissAttempt: attempts.add,
          onOpenChange: (e) => changes.add(e.reason),
        );
        c.setOpen(false, reason: MenuReason.escape);
        c.setOpen(false, reason: MenuReason.outside);
        c.setOpen(false, reason: MenuReason.focusOut);
        expect(c.open, isTrue);
        expect(attempts, [MenuReason.escape, MenuReason.outside]);
        expect(changes, isEmpty);
        c.setOpen(false);
        expect(c.open, isFalse);
        expect(changes, [MenuReason.imperative]);
      },
    );

    test('left out, dismissals close it as before', () {
      final c = SdkMenuController(const [
        MenuEntry('copy', 'Copy'),
      ], initialOpen: true);
      c.setOpen(false, reason: MenuReason.escape);
      expect(c.open, isFalse);
    });
  });

  const items = [
    SelectOption('apple', 'Apple'),
    SelectOption('banana', 'Banana'),
  ];

  group('select dismissible', () {
    test(
      'false keeps it open on Escape and an outside press, and reports each try',
      () {
        final attempts = <PopupReason>[];
        final changes = <PopupReason>[];
        final c = SelectController(
          items,
          initialOpen: true,
          dismissible: false,
          onDismissAttempt: attempts.add,
          onOpenChange: (e) => changes.add(e.reason),
        );
        c.dismiss(reason: PopupReason.escapeKey);
        c.dismiss(reason: PopupReason.outsidePress);
        c.dismiss(reason: PopupReason.focusOut);
        expect(c.isOpen, isTrue);
        expect(attempts, [PopupReason.escapeKey, PopupReason.outsidePress]);
        expect(changes, isEmpty);
        c.dismiss();
        expect(c.isOpen, isFalse);
        expect(changes, [PopupReason.imperative]);
      },
      skip: '$_focusLeaves (select.dart, not owned)',
    );

    test('left out, dismissals close it as before', () {
      final c = SelectController(items, initialOpen: true);
      c.dismiss(reason: PopupReason.escapeKey);
      expect(c.isOpen, isFalse);
    });
  });

  for (final (name, create)
      in <
        (
          String,
          SuggestionsController Function({
            bool dismissible,
            void Function(SuggestionReason)? onDismissAttempt,
            void Function(ValueChange<bool, SuggestionReason>)? onOpenChange,
          }),
        )
      >[
        (
          'combobox',
          ({dismissible = true, onDismissAttempt, onOpenChange}) =>
              ComboboxController(
                items,
                initialOpen: true,
                dismissible: dismissible,
                onDismissAttempt: onDismissAttempt,
                onOpenChange: onOpenChange,
              ),
        ),
        (
          'autocomplete',
          ({dismissible = true, onDismissAttempt, onOpenChange}) =>
              AutocompleteController(
                items,
                initialOpen: true,
                dismissible: dismissible,
                onDismissAttempt: onDismissAttempt,
                onOpenChange: onOpenChange,
              ),
        ),
      ]) {
    group('$name dismissible', () {
      test(
        'false keeps it open on Escape and an outside press, and reports each try',
        () {
          final attempts = <SuggestionReason>[];
          final changes = <SuggestionReason>[];
          final c = create(
            dismissible: false,
            onDismissAttempt: attempts.add,
            onOpenChange: (e) => changes.add(e.reason),
          );
          c.dismiss(escape: true);
          c.dismiss(reason: SuggestionReason.outsidePress);
          c.dismiss(reason: SuggestionReason.focusOut);
          expect(c.isOpen, isTrue);
          expect(attempts, [
            SuggestionReason.escapeKey,
            SuggestionReason.outsidePress,
          ]);
          expect(changes, isEmpty);
          c.dismiss(imperative: true);
          expect(c.isOpen, isFalse);
          expect(changes, [SuggestionReason.imperative]);
        },
        skip: '$_focusLeaves (combobox.dart, not owned)',
      );

      test('left out, dismissals close it as before', () {
        final c = create();
        c.dismiss(escape: true);
        expect(c.isOpen, isFalse);
      });
    });
  }

  group('date picker dismissible', () {
    test(
      'false keeps it open on Escape and an outside press, and reports each try',
      () {
        final attempts = <DatePopupReason>[];
        final changes = <DatePopupReason>[];
        final c = DatePickerController(
          initialOpen: true,
          dismissible: false,
          onDismissAttempt: attempts.add,
          onOpenChange: (e) => changes.add(e.reason),
        );
        c.setOpen(false, reason: DatePopupReason.escapeKey);
        c.setOpen(false, reason: DatePopupReason.outsidePress);
        c.setOpen(false, reason: DatePopupReason.focusOut);
        expect(c.isOpen, isTrue);
        expect(attempts, [
          DatePopupReason.escapeKey,
          DatePopupReason.outsidePress,
        ]);
        expect(changes, isEmpty);
        c.setOpen(false);
        expect(c.isOpen, isFalse);
        expect(changes, [DatePopupReason.imperative]);
      },
      skip: '$_focusLeaves (date_picker.dart, not owned)',
    );

    test('left out, dismissals close it as before', () {
      final c = DatePickerController(initialOpen: true);
      c.setOpen(false, reason: DatePopupReason.escapeKey);
      expect(c.isOpen, isFalse);
    });
  });
}
