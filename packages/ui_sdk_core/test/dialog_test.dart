import 'dart:async';
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('confirmation signals withdraw queued and open questions', () async {
    final queue = ConfirmQueue<String>();
    final openSignal = PopupOpenSignal();
    final queuedSignal = PopupOpenSignal();
    final current = queue('first', openSignal);
    final queued = queue('second', queuedSignal);
    final next = queue('next');

    queuedSignal.cancel();
    expect(await queued, isFalse);
    expect(queue.controller.payload, 'first');
    openSignal.cancel();
    expect(await current, isFalse);
    await Future<void>.delayed(Duration.zero);
    expect(queue.controller.payload, 'next');
    queue.controller.close(value: 'confirm');
    expect(await next, isTrue);
    expect(await queue('cancelled before enqueue', openSignal), isFalse);
  });

  test(
    'nested stack notifications follow the deepest open branch and its owner',
    () async {
      final parent = DialogController<void, void>(initialOpen: true);
      final child = DialogController<void, void>(controlledOpen: false)
        ..bindParent(parent);
      final inner = DialogController<void, void>()..bindParent(child);
      final sibling = DialogController<void, void>()..bindParent(parent);
      final depths = <int>[];
      parent.addListener(() => depths.add(parent.stackDepth));
      child.syncOpen(true);
      sibling.open();
      await Future<void>.delayed(Duration.zero);
      inner.open();
      await Future<void>.delayed(Duration.zero);
      inner.bindParent(parent);
      await Future<void>.delayed(Duration.zero);
      child.syncOpen(false);
      expect(child.closedByOwner, isTrue);
      sibling.close();
      inner.unmount();
      await Future<void>.delayed(Duration.zero);
      expect(depths, [1, 2, 1, 0]);
    },
  );

  test(
    'controlled close keeps the input source through acknowledgement and nested dismissal',
    () async {
      final requests = <ChangeSource>[];
      final parent = DialogController<void, int>(
        controlledOpen: false,
        onOpenChange: (change) {
          expect(change.source, currentChangeSource);
          requests.add(change.source);
        },
      );
      final child = PopoverController<void, int>()..bindParent(parent);
      final closed = withChangeSource(ChangeSource.mouse, () => parent.open());
      parent.syncOpen(true);
      final nested = child.open();
      withChangeSource(
        ChangeSource.keyboard,
        () => parent.close(reason: PopupReason.escapeKey, value: 12),
      );
      withChangeSource(ChangeSource.touch, () => parent.syncOpen(false));
      expect(parent.closedByOwner, isFalse);
      final result = await closed!;
      expect((result.value, result.source), (12, ChangeSource.keyboard));
      final nestedResult = await nested!;
      expect(
        (nestedResult.reason, nestedResult.source),
        (PopupReason.parentClose, ChangeSource.keyboard),
      );
      expect(requests, [ChangeSource.programmatic, ChangeSource.keyboard]);
      child.unmount();
      parent.unmount();
    },
  );

  test(
    'imperative popup results distinguish agent calls from ambient input',
    () async {
      final dialog = DialogController<void, void>();
      final menu = SdkMenuController(const []);
      for (final cause in [ChangeSource.mouse, ChangeSource.agent]) {
        final result = dialog.open();
        final selected = menu.show();
        withChangeSource(cause, () {
          dialog.close();
          menu.close();
        });
        final expected = cause == ChangeSource.agent
            ? cause
            : ChangeSource.programmatic;
        expect((await result!).source, expected);
        expect((await selected).source, expected);
      }
      dialog.unmount();
      menu.dispose();
    },
  );

  test(
    'an owner sees the proposed close value before deciding whether to accept it',
    () async {
      late PopoverController<String, int> c;
      final seen = <(bool, int?)>[];
      c = PopoverController(
        controlledOpen: false,
        onOpenChange: (change) {
          seen.add((change.value, change.returnValue));
          c.syncOpen(change.value);
          if (change.returnValue == 1) change.cancel();
        },
      );
      final result = c.open();
      expect(c.close(value: 1), isFalse);
      expect(c.isOpen, isTrue);
      expect(c.close(value: 2), isTrue);
      expect((await result!).value, 2);
      expect(seen, [(true, null), (false, 1), (false, 2)]);
      c.unmount();
    },
  );

  test(
    'dialog keeps its last payload across close, veto and controlled rollback',
    () async {
      var vetoOpen = false;
      final payloads = <String?>[], seen = <String?>[];
      late DialogController<String, void> c;
      c = DialogController(
        controlledOpen: false,
        onPayloadChange: (change) {
          payloads.add(change.value);
          if (change.value == 'refused' ||
              vetoOpen && change.value == 'first') {
            change.cancel();
          }
        },
        onOpenChange: (change) {
          if (change.value) {
            seen.add(c.payload);
            if (vetoOpen) change.cancel();
          }
        },
      );
      final first = c.open(payload: 'first');
      c.syncOpen(true);
      c.close();
      c.syncOpen(false);
      await first;
      expect(c.payload, 'first');
      vetoOpen = true;
      expect(c.open(payload: 'another'), isNull);
      expect(c.payload, 'first');
      vetoOpen = false;
      final pending = c.open(payload: 'next');
      expect(c.payload, 'next');
      expect(c.open(payload: 'final'), same(pending));
      c.syncOpen(false);
      await pending;
      expect(c.payload, 'first');
      final refused = c.open(payload: 'refused');
      c.syncOpen(true);
      expect(c.payload, 'first');
      c.syncOpen(false);
      await refused;
      final clear = c.open();
      c.syncOpen(true);
      expect(c.payload, isNull);
      c.unmount();
      await clear;
      expect(payloads, [
        'first',
        'another',
        'first',
        'next',
        'final',
        'refused',
        null,
      ]);
      expect(seen, ['first', 'another', 'next', 'final', 'first', null]);
    },
  );

  test(
    'unmounting inside a payload callback prevents the opening from committing',
    () {
      late DialogController<String, void> c;
      c = DialogController(
        onPayloadChange: (_) => c.unmount(),
        onOpenChange: (_) => fail('opening continued after unmount'),
      );
      expect(c.open(payload: 'gone'), isNull);
      expect(c.isOpen, isFalse);
      expect(c.payload, isNull);
    },
  );
  test(
    'a shared signal closes each live popup through its own controller',
    () async {
      final signal = PopupOpenSignal();
      final vetoed = DialogController<String, String>(
        alert: true,
        onOpenChange: (change) {
          if (!change.value) change.cancel();
        },
      );
      final popups = <DialogController<String, String>>[
        DialogController(),
        PopoverController(),
        DrawerController(),
        HoverCardController(),
        TooltipController(group: TooltipGroup()),
        vetoed,
      ];
      final sessions = [
        for (final c in popups) c.open(payload: 'first', signal: signal)!,
      ];
      final previous = popups.first;
      previous.close(value: 'done');
      final replacement = previous.open(payload: 'next');
      signal.cancel();
      expect(previous.isOpen, isTrue);
      expect((await sessions.first).value, 'done');
      for (var i = 1; i < popups.length - 1; i++) {
        expect(popups[i].isOpen, isFalse);
        expect((await sessions[i]).reason, PopupReason.imperative);
      }
      expect(vetoed.isOpen, isTrue);
      for (final c in popups) {
        c.unmount();
      }
      expect((await sessions.last).reason, PopupReason.unmount);
      expect((await replacement!).reason, PopupReason.unmount);
    },
  );

  test('an expired dialog opening skips payload and owner callbacks', () async {
    final changes = <bool>[];
    final c = DialogController<String, int>(
      controlledOpen: false,
      onOpenChange: (e) => changes.add(e.value),
    );
    final expired = PopupOpenSignal()..cancel();
    expect((await c.open(signal: expired)!).reason, PopupReason.imperative);
    expect(changes, isEmpty);
    final signal = PopupOpenSignal();
    final waiting = c.open(payload: 'active', signal: signal)!;
    c.syncOpen(true);
    expect(
      (await c.open(signal: expired, payload: 'stale')!).reason,
      PopupReason.imperative,
    );
    expect(c.payload, 'active');
    expect(c.open(signal: signal), same(waiting));
    signal.cancel();
    expect(changes, [true, false]);
    expect(c.isOpen, isTrue);
    c.syncOpen(false);
    expect((await waiting).reason, PopupReason.imperative);
    c.unmount();
  });

  test(
    'controlled dialogs commit and release the trigger with their session',
    () async {
      final dialog = DialogController<String, void>(
        controlledOpen: false,
        onPayloadChange: (change) {
          if (change.value == 'veto') change.cancel();
        },
      );
      final first = Object(), second = Object();
      final pending = withChangeSource(
        ChangeSource.keyboard,
        () => dialog.openFrom(
          first,
          payload: 'file',
          reason: PopupReason.shortcut,
        ),
      );
      expect(dialog.openingReason, isNull);
      expect(dialog.openingSource, isNull);
      expect(dialog.openingTrigger, isNull);
      dialog.syncOpen(true);
      expect(dialog.openingTrigger, first);
      expect(dialog.openingReason, PopupReason.shortcut);
      expect(dialog.openingSource, ChangeSource.keyboard);
      withChangeSource(
        ChangeSource.touch,
        () => dialog.openFrom(second, payload: 'veto'),
      );
      expect(dialog.openingTrigger, second);
      expect(dialog.payload, 'file');
      expect(dialog.openingReason, PopupReason.triggerPress);
      expect(dialog.openingSource, ChangeSource.touch);
      dialog.openFrom(second, payload: 'file');
      expect(dialog.openingTrigger, second);
      dialog.close();
      expect(dialog.openingTrigger, second);
      dialog.syncOpen(false);
      expect(dialog.openingTrigger, isNull);
      await pending;
      expect(dialog.openingReason, isNull);
      expect(dialog.openingSource, isNull);
      final cancelled = dialog.openFrom(first);
      dialog.syncOpen(false);
      await cancelled;
      dialog.syncOpen(true);
      expect(dialog.openingReason, PopupReason.imperative);
      expect(dialog.openingSource, ChangeSource.programmatic);
      expect(dialog.openingTrigger, isNull);
    },
  );

  test(
    'controlled dialogs preserve payload and result through deferred and synchronous updates',
    () async {
      final reasons = <PopupReason>[];
      final c = DialogController<String, int>(
        controlledOpen: false,
        onOpenChange: (e) => reasons.add(e.reason),
      );
      final result = c.open(payload: 'draft', reason: PopupReason.triggerPress);
      expect(c.isOpen, false);
      c.syncOpen(true);
      expect(c.payload, 'draft');
      expect(c.close(value: 7, reason: PopupReason.closePress), true);
      expect(c.isOpen, true);
      c.syncOpen(false);
      expect((await result!).value, 7);
      expect(reasons, [PopupReason.triggerPress, PopupReason.closePress]);
      final abandoned = c.open();
      c.unmount();
      expect((await abandoned!).reason, PopupReason.unmount);
      late DialogController<void, int> immediate;
      immediate = DialogController(
        controlledOpen: true,
        onOpenChange: (e) {
          immediate.syncOpen(e.value);
          if (e.reason == PopupReason.escapeKey) e.cancel();
        },
      );
      expect(immediate.isOpen, true);
      final initial = immediate.open();
      expect(immediate.close(reason: PopupReason.escapeKey), false);
      expect(immediate.isOpen, true);
      expect(immediate.close(value: 9), true);
      expect((await initial!).value, 9);
      final reopened = immediate.open();
      expect(immediate.isOpen, true);
      immediate.unmount();
      expect((await reopened!).reason, PopupReason.unmount);
    },
  );
  test(
    'uncontrolled initially open dialog closes using the normal lifecycle',
    () async {
      final c = DialogController<void, void>(initialOpen: true);
      final result = c.open();
      c.close(reason: PopupReason.escapeKey);
      expect((await result!).reason, PopupReason.escapeKey);
    },
  );
  test(
    'pending close actions suppress dismissal and ignore completion from an old session',
    () async {
      final c = DialogController<String, int>();
      final result = c.open(payload: 'first'), gate = Completer<void>();
      final running = c.pressClose(value: 1, action: () => gate.future);
      expect(c.close(reason: PopupReason.escapeKey), false);
      expect(await c.pressClose(value: 2), false);
      expect(c.close(value: 3), true);
      expect((await result!).value, 3);
      final second = c.open(payload: 'second');
      gate.complete();
      expect(await running, false);
      expect(c.isOpen, true);
      expect(
        await c.pressClose(action: () => throw StateError('retry')),
        false,
      );
      expect(c.actionError('close'), isA<StateError>());
      expect(await c.pressClose(value: 4, action: () {}), true);
      expect((await second!).reason, PopupReason.action);
    },
  );
  test(
    'openers share a result and vetoed dismissal keeps the session',
    () async {
      final refused = <PopupReason>[];
      final c = DialogController<String, int>(
        dismissible: false,
        onDismissAttempt: refused.add,
      );
      final result = c.open(payload: 'one');
      final second = c.open(payload: 'two');
      expect(identical(result, second), true);
      expect(c.payload, 'two');
      expect(c.close(reason: PopupReason.escapeKey), false);
      expect(refused, [PopupReason.escapeKey]);
      expect(c.close(value: 3, reason: PopupReason.closePress), true);
      expect((await result!).value, 3);
      final reopened = c.open();
      c.unmount();
      expect((await reopened!).reason, PopupReason.unmount);
    },
  );
  test('alert refuses outside press and open changes are cancellable', () {
    final c = DialogController<void, void>(
      alert: true,
      onOpenChange: (e) {
        if (e.reason == PopupReason.imperative) e.cancel();
      },
    );
    expect(c.open(), isNull);
    c.open(reason: PopupReason.triggerPress);
    expect(c.close(reason: PopupReason.outsidePress), false);
    expect(c.close(reason: PopupReason.escapeKey), true);
  });
}
