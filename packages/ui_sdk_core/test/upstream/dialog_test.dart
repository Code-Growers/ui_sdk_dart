import 'dart:async';

import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream dialog.test.ts cases not already covered.
void main() {
  group('labelling', () {
    test(
      'an open dialog is named by its title until its parts bind, as on the server',
      () {
        final instance = dialogPrimitive.create(
          const SdkDialogOptions.declarative(id: 'd', defaultOpen: true),
        );
        addTearDown(instance.dispose);
        final content = instance.parts.content.resolve(null);
        expect(content.open, isTrue);
        expect(content.labelledBy, 'd-title');
        expect(content.describedBy, isNull);
        expect(content.alert, isFalse);
      },
    );

    test('an alert dialog has its own role', () {
      final instance = alertDialogPrimitive.create(
        const SdkDialogOptions.declarative(id: 'a', defaultOpen: true),
      );
      addTearDown(instance.dispose);
      expect(instance.parts.content.resolve(null).alert, isTrue);
    });
  });

  group('modality', () {
    test(
      "trap-focus and false aren't marked modal, since the page stays usable",
      () {
        for (final options in const [
          SdkDialogOptions.declarative(
            id: 'd',
            defaultOpen: true,
            modal: false,
          ),
          SdkDialogOptions.declarative(
            id: 'd',
            defaultOpen: true,
            trapFocus: true,
          ),
        ]) {
          final instance = dialogPrimitive.create(options);
          addTearDown(instance.dispose);
          expect(instance.parts.content.resolve(null).modal, isFalse);
          expect(instance.parts.backdrop.resolve(null).modal, isFalse);
        }
      },
    );

    test('an alert dialog is always modal', () {
      final instance = alertDialogPrimitive.create(
        const SdkDialogOptions.declarative(
          id: 'a',
          defaultOpen: true,
          modal: false,
        ),
      );
      addTearDown(instance.dispose);
      expect(instance.parts.content.resolve(null).modal, isTrue);
    });

    test(
      "a modal dialog's trigger has no aria-expanded, and a non-modal one's does",
      () {
        final modal = DialogController<void, void>();
        expect(modal.triggerState('t').expanded, isNull);
        final nonmodal = DialogController<void, void>()
          ..syncTriggerPresentation(modal: false);
        expect(nonmodal.triggerState('t').expanded, isFalse);
      },
    );

    test('changing modal after mount re-renders with the new value', () {
      final instance = dialogPrimitive.create(
        const SdkDialogOptions.declarative(id: 'd', defaultOpen: true),
      );
      addTearDown(instance.dispose);
      instance.updateOptions(
        const SdkDialogOptions.declarative(
          id: 'd',
          defaultOpen: true,
          modal: false,
        ),
      );
      expect(instance.parts.content.resolve(null).modal, isFalse);
      // The renderer publishes the mounted modality to triggers.
      final c = instance.api.controller..syncTriggerPresentation(modal: false);
      expect(c.triggerState('t').expanded, isTrue);
    });
  });

  group('closing', () {
    test(
      "a Close part's value is the return value, and onOpenChange gets it",
      () {
        final changes = <(bool, PopupReason, Object?)>[];
        final instance = dialogPrimitive.create(
          SdkDialogOptions.declarative(
            id: 'd',
            defaultOpen: true,
            onOpenChange: (c) =>
                changes.add((c.value, c.reason, c.returnValue)),
          ),
        );
        addTearDown(instance.dispose);
        instance.parts.close.resolve(const DialogCloseProps(value: 'save'))
          ..press();
        expect(changes, [(false, PopupReason.closePress, 'save')]);
        expect(instance.api.isOpen, isFalse);
      },
    );

    test(
      'closeOnOutsidePress false keeps a dialog open on an outside press, and Escape still closes it',
      () {
        final c = DialogController<void, void>(
          initialOpen: true,
          closeOnOutsidePress: false,
        );
        expect(c.close(reason: PopupReason.outsidePress), isFalse);
        expect(c.isOpen, isTrue);
        expect(c.close(reason: PopupReason.escapeKey), isTrue);
        expect(c.isOpen, isFalse);
      },
    );

    test("a non-modal dialog doesn't close on an outside press by default", () {
      // The renderer asks the policy with the mounted modality before closing.
      final c = DialogController<void, void>(initialOpen: true);
      expect(c.outsideCloses(modal: false), isFalse);
      expect(c.outsideCloses(modal: true), isTrue);
      expect(c.isOpen, isTrue);
    });

    test('canceling the close keeps it open', () {
      final instance = dialogPrimitive.create(
        SdkDialogOptions.declarative(
          id: 'd',
          defaultOpen: true,
          onOpenChange: (change) => change.cancel(),
        ),
      );
      addTearDown(instance.dispose);
      instance.parts.close.resolve(const DialogCloseProps()).press();
      expect(instance.api.isOpen, isTrue);
    });
  });

  group('dismissal policy', () {
    test(
      'dismissals close unless dismissible is false, which makes them attempts',
      () {
        const reasons = [
          PopupReason.escapeKey,
          PopupReason.outsidePress,
          PopupReason.back,
        ];
        for (final reason in reasons) {
          final open = DialogController<void, void>(initialOpen: true);
          expect(open.close(reason: reason), isTrue);
          final attempts = <PopupReason>[];
          final kept = DialogController<void, void>(
            initialOpen: true,
            dismissible: false,
            onDismissAttempt: attempts.add,
          );
          expect(kept.close(reason: reason), isFalse);
          expect(attempts, [reason]);
        }
      },
    );

    test(
      'Close parts, triggers and the controller close a non-dismissible dialog',
      () {
        for (final reason in const [
          PopupReason.closePress,
          PopupReason.triggerPress,
          PopupReason.imperative,
          PopupReason.action,
        ]) {
          final attempts = <PopupReason>[];
          final c = DialogController<void, void>(
            initialOpen: true,
            dismissible: false,
            onDismissAttempt: attempts.add,
          );
          expect(c.close(reason: reason), isTrue, reason: '$reason');
          expect(attempts, isEmpty);
        }
      },
    );

    test("an outside press is an attempt when outside presses don't close", () {
      final attempts = <PopupReason>[];
      DialogController<void, void> make() => DialogController<void, void>(
        initialOpen: true,
        closeOnOutsidePress: false,
        onDismissAttempt: attempts.add,
      );
      expect(make().close(reason: PopupReason.outsidePress), isFalse);
      expect(attempts, [PopupReason.outsidePress]);
      expect(make().close(reason: PopupReason.escapeKey), isTrue);
      expect(attempts, [PopupReason.outsidePress]);
    });

    test('a running action blocks everything but the controller', () async {
      final attempts = <PopupReason>[];
      DialogController<void, void> pending(Completer<void> gate) {
        final c = DialogController<void, void>(
          initialOpen: true,
          onDismissAttempt: attempts.add,
        );
        c.pressClose(action: () => gate.future);
        return c;
      }

      final gate = Completer<void>();
      final a = pending(gate);
      expect(a.close(reason: PopupReason.escapeKey), isFalse);
      expect(attempts, [PopupReason.escapeKey]);
      // Another Close part is refused silently.
      expect(await a.pressClose(), isFalse);
      expect(attempts, [PopupReason.escapeKey]);
      expect(a.isOpen, isTrue);
      expect(a.close(), isTrue);
      expect(pending(gate).close(reason: PopupReason.action), isTrue);
      gate.complete();
    });

    test(
      'Escape on a non-dismissible dialog reports the attempt and keeps it open',
      () {
        final attempts = <PopupReason>[];
        final changes = <PopupReason>[];
        final instance = dialogPrimitive.create(
          SdkDialogOptions.declarative(
            id: 'd',
            defaultOpen: true,
            dismissible: false,
            onDismissAttempt: attempts.add,
            onOpenChange: (change) => changes.add(change.reason),
          ),
        );
        addTearDown(instance.dispose);
        final c = instance.api.controller;
        c.close(reason: PopupReason.escapeKey);
        c.close(reason: PopupReason.back);
        expect(attempts, [PopupReason.escapeKey, PopupReason.back]);
        expect(changes, isEmpty);
        instance.parts.close.resolve(const DialogCloseProps()).press();
        expect(changes, [PopupReason.closePress]);
      },
    );
  });

  group('actions', () {
    test(
      "a Close part's async action keeps the dialog open and pending, then closes with reason action",
      () async {
        final changes = <(bool, PopupReason, Object?)>[];
        final instance = alertDialogPrimitive.create(
          SdkDialogOptions.declarative(
            id: 'a',
            defaultOpen: true,
            onOpenChange: (c) =>
                changes.add((c.value, c.reason, c.returnValue)),
          ),
        );
        addTearDown(instance.dispose);
        final gate = Completer<void>();
        final props = DialogCloseProps(
          key: 'delete',
          value: 'confirm',
          action: () => gate.future,
        );
        instance.parts.close.resolve(props).press();
        expect(instance.api.isOpen, isTrue);
        expect(instance.api.controller.pendingAction, 'delete');
        expect(instance.parts.close.resolve(props).pending, isTrue);
        // Another Close part does nothing meanwhile.
        const cancel = DialogCloseProps(key: 'cancel');
        instance.parts.close.resolve(cancel).press();
        await Future<void>.delayed(Duration.zero);
        expect(instance.api.isOpen, isTrue);
        gate.complete();
        await Future<void>.delayed(Duration.zero);
        expect(changes, [(false, PopupReason.action, 'confirm')]);
        expect(instance.api.isOpen, isFalse);
        expect(instance.api.controller.pendingAction, isNull);
        expect(instance.parts.close.resolve(cancel).pending, isFalse);
      },
    );

    test(
      'an action that settles after its dialog closed and reopened leaves the new one alone',
      () async {
        final controller = DialogController<Object?, Object?>();
        final instance = dialogPrimitive.create(
          SdkDialogOptions(controller: controller, id: 'd'),
        );
        addTearDown(instance.dispose);
        final finish = Completer<void>(), fail = Completer<void>();
        controller.open();
        instance.parts.close
            .resolve(
              DialogCloseProps(
                key: 'delete',
                value: 'confirm',
                action: () => finish.future,
              ),
            )
            .press();
        controller.close();
        final second = controller.open();
        expect(controller.isOpen, isTrue);
        expect(controller.pendingAction, isNull);
        instance.parts.close
            .resolve(DialogCloseProps(key: 'retry', action: () => fail.future))
            .press();
        controller.close();
        controller.open();
        finish.complete();
        fail.completeError(StateError('Offline'));
        await Future<void>.delayed(Duration.zero);
        expect(controller.isOpen, isTrue);
        expect(controller.pendingAction, isNull);
        expect(controller.actionError('retry'), isNull);
        expect(controller.actionError('delete'), isNull);
        controller.close(value: 'cancel');
        expect((await second!).reason, PopupReason.imperative);
      },
    );
  });

  group('actions (rejected)', () {
    test(
      'a rejected action keeps the dialog open and shows the error until the next press',
      () async {
        final instance = alertDialogPrimitive.create(
          const SdkDialogOptions.declarative(id: 'a', defaultOpen: true),
        );
        addTearDown(instance.dispose);
        final props = DialogCloseProps(
          key: 'delete',
          action: () => Future<void>.error(StateError('Offline')),
        );
        instance.parts.close.resolve(props).press();
        await Future<void>.delayed(Duration.zero);
        await Future<void>.delayed(Duration.zero);
        expect(instance.api.isOpen, isTrue);
        expect(instance.api.controller.pendingAction, isNull);
        final state = instance.parts.close.resolve(props);
        expect((state.error as StateError).message, 'Offline');
        expect(state.pending, isFalse);
        instance.parts.close
            .resolve(DialogCloseProps(key: 'delete', action: () {}))
            .press();
        await Future<void>.delayed(Duration.zero);
        expect(instance.api.isOpen, isFalse);
      },
    );
  });

  group('typed results', () {
    test('open() resolves with the result close() passes, typed', () async {
      final c = DialogController<({String id}), ({String id})>();
      final result = c.open(payload: (id: '1'));
      c.close(value: (id: '42'));
      final settled = await result!;
      expect(settled.reason, PopupReason.imperative);
      expect(settled.value?.id, '42');
    });

    test(
      'leaving the page keeps a controller another instance attached to since',
      () {
        final controller = DialogController<Object?, Object?>();
        final first = dialogPrimitive.create(
          SdkDialogOptions(controller: controller, id: 'a'),
        );
        final second = dialogPrimitive.create(
          SdkDialogOptions(controller: controller, id: 'b'),
        );
        addTearDown(second.dispose);
        first.dispose();
        controller.open();
        expect(second.api.isOpen, isTrue);
        expect(second.context.state, isTrue);
      },
    );
  });
  group('debug', () {
    test(
      'a Close action going pending and failing logs, like a change',
      () async {
        final lines = <String>[];
        await runZoned(
          () async {
            final c = DialogController<void, void>(initialOpen: true)
              ..debugId = 'd';
            await c.pressClose(action: () => Future<void>.error('offline'));
          },
          zoneSpecification: ZoneSpecification(
            print: (_, _, _, line) => lines.add(line),
          ),
        );
        expect(lines.where((line) => !line.contains(' open:')), [
          contains('dialog#d pending: true (action'),
          contains('dialog#d pending: false (action'),
          contains('dialog#d error: offline (action'),
        ]);
      },
    );
  });
}
