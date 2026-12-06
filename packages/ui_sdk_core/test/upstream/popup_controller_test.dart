import 'package:fake_async/fake_async.dart';
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream popup-controller.test.ts cases.
void main() {
  group('why a controlled popup closed', () {
    void refuseCloses(PopupOpenChange<PopupReason, Object?> change) {
      if (!change.value) change.cancel();
    }

    test(
      'a close the owner canceled leaves nothing for a later close to report',
      () async {
        final c = PopoverController<Object?, Object?>(
          controlledOpen: false,
          onOpenChange: refuseCloses,
        );
        final result = c.open()!;
        c.syncOpen(true);
        c.close(reason: PopupReason.escapeKey);
        c.syncOpen(false);
        final settled = await result;
        expect(settled.reason, PopupReason.imperative);
        expect(settled.source, ChangeSource.programmatic);
        expect(settled.value, isNull);
      },
    );

    test(
      'a close the owner applies later keeps its reason and return value',
      () async {
        final c = PopoverController<Object?, Object?>(controlledOpen: false);
        final result = c.open()!;
        c.syncOpen(true);
        c.close(reason: PopupReason.escapeKey, value: 'kept');
        c.syncOpen(false);
        final settled = await result;
        expect(settled.reason, PopupReason.escapeKey);
        expect(settled.source, ChangeSource.programmatic);
        expect(settled.value, 'kept');
      },
    );

    test(
      'a combobox closed by its prop alone reverts its text as imperative, whatever closed it before',
      () {
        final reasons = <SuggestionReason>[];
        final c = ComboboxController(
          const [
            SelectOption('apple', 'Apple'),
            SelectOption('banana', 'Banana'),
          ],
          controlledOpen: true,
          onQueryChange: (change) => reasons.add(change.reason),
        );
        c.setQuery('ap');
        c.dismiss(escape: true);
        c.syncOpen(false);
        c.syncOpen(true);
        c.setQuery('ba');
        c.syncOpen(false);
        expect(reasons, [
          SuggestionReason.imperative,
          SuggestionReason.escapeKey,
          SuggestionReason.imperative,
          SuggestionReason.imperative,
        ]);
      },
    );
  });

  group("a controller's event", () {
    // Dart hands the renderer event to a controller call through
    // withChangeEvent rather than an `{ event }` argument.
    test('reaches onOpenChange, which still hears imperative', () {
      final changes = <PopupOpenChange<PopupReason, Object?>>[];
      final c = PopoverController<Object?, Object?>(onOpenChange: changes.add);
      final event = Object();
      withChangeEvent(event, () => c.open());
      expect(changes.last.value, isTrue);
      expect(changes.last.reason, PopupReason.imperative);
      expect(changes.last.event, same(event));
      withChangeEvent(event, () => c.toggle());
      expect(changes.last.value, isFalse);
      expect(changes.last.reason, PopupReason.imperative);
      expect(changes.last.event, same(event));
    });
  });

  group('drift the shared steps removed', () {
    test('onOpenChange hears what closed a popover reported', () {
      final changes = <PopupOpenChange<PopupReason, Object?>>[];
      final c = PopoverController<Object?, Object?>(
        initialOpen: true,
        onOpenChange: changes.add,
      );
      c.close(value: 'saved');
      expect(changes.single.value, isFalse);
      expect(changes.single.returnValue, 'saved');
    });

    test(
      'a tooltip trigger taking over drops the anchor a controller passed',
      () {
        final c = TooltipController<Object?>();
        const point = (x: 10.0, y: 20.0, width: 0.0, height: 0.0);
        c.open(anchor: point);
        expect(c.anchor, point);
        c.enterFrom('b', payload: 2);
        expect(c.payload, 2);
        expect(c.anchor, isNull);
        c.close();
      },
    );

    test(
      'an open given an aborted signal leaves a pending hover open alone',
      () {
        fakeAsync((async) {
          final c = PopoverController<Object?, Object?>(
            openOnHover: true,
            delay: const Duration(milliseconds: 100),
          );
          c.enterFrom('a');
          PopupResult<Object?>? result;
          c.open(signal: PopupOpenSignal()..cancel())!.then((r) => result = r);
          async.flushMicrotasks();
          expect(result!.reason, PopupReason.imperative);
          expect(result!.source, ChangeSource.programmatic);
          async.elapse(const Duration(milliseconds: 100));
          expect(c.isOpen, isTrue);
        });
      },
    );
  });
}
