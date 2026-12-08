import 'dart:async';
import 'package:fake_async/fake_async.dart';
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('toast progress follows pauses, updates and the closing countdown', () {
    fakeAsync((time) {
      final toaster = Toaster();
      final region = ToastRegionController(toaster, now: () => time.elapsed)
        ..attach();
      toaster.show('Saved', id: 'save', duration: const Duration(seconds: 4));
      time.elapse(const Duration(seconds: 1));
      expect(region.progress('save')?.fraction, .75);
      region.pause('hover');
      time.elapse(const Duration(seconds: 2));
      expect(region.progress('save')?.fraction, .75);
      expect(region.progress('save')?.paused, isTrue);
      region.resume('hover');
      time.elapse(const Duration(seconds: 1));
      expect(region.progress('save')?.fraction, .5);
      toaster.show('Updated', id: 'save', duration: const Duration(seconds: 2));
      expect(region.progress('save')?.fraction, 1);
      time.elapse(const Duration(seconds: 2));
      expect(region.progress('save')?.fraction, 0);
      expect(region.progress('save')?.paused, isTrue);
      region.finishExit(region.items.single.toast);
      expect(region.progress('save'), isNull);
      region.dispose();
    });
  });

  test(
    'leaving entries retain their index and pending announcements wait one second',
    () => fakeAsync((time) {
      final q = Toaster(), done = Completer<void>();
      final a = q.show(
        'Undo',
        persistent: true,
        action: ToastAction('Undo', run: () => done.future),
      );
      final r = ToastRegionController(q, maxVisible: 1)..attach();
      q.activate(a);
      time.elapse(const Duration(milliseconds: 999));
      expect(r.announcePending, false);
      time.elapse(const Duration(milliseconds: 1));
      expect(r.announcePending, true);
      final b = q.show('Next', persistent: true);
      final leaving = r.items.last;
      expect(leaving.leaving, true);
      expect(leaving.index, 0);
      expect(r.announcePending, false);
      q.dismiss(b);
      r.finishExit(leaving.toast);
      expect(r.items.firstWhere((e) => e.toast.id == a).leaving, false);
      done.complete();
      time.flushMicrotasks();
      for (final row in r.items.toList()) {
        r.finishExit(row.toast);
      }
      expect(r.items, isEmpty);
      r.dispose();
    }),
  );
  test(
    'only visible, unpaused time counts, and updating restarts the countdown',
    () => fakeAsync((time) {
      const d = Duration(seconds: 1);
      final q = Toaster(defaultDuration: d),
          r = ToastRegionController(q, maxVisible: 1, now: () => time.elapsed);
      final first = q.show('First');
      time.elapse(d);
      expect(q.entry(first), isNotNull);
      r.attach();
      time.elapse(d * 0.4);
      final second = q.show('Second');
      time.elapse(d * 0.5);
      r.pause('hover');
      r.pause('focus');
      time.elapse(d);
      r.resume('hover');
      time.elapse(d);
      expect(q.entry(second), isNotNull);
      r.resume('focus');
      q.update(second, title: 'Updated');
      time.elapse(d * 0.9);
      expect(q.entries.first.title, 'Updated');
      time.elapse(d * 0.1);
      expect(q.entry(second), isNull);
      time.elapse(d * 0.59);
      expect(q.entry(first), isNotNull);
      time.elapse(d * 0.01);
      expect(q.entries, isEmpty);
      r.dispose();
    }),
  );
  test(
    'canceled timeout retries and loading stays until the promise settles',
    () => fakeAsync((time) {
      final q = Toaster(defaultDuration: const Duration(seconds: 1));
      int attempts = 0;
      final r = ToastRegionController(q, now: () => time.elapsed)..attach();
      q.show(
        'Saved',
        onDismiss: (e) {
          if (attempts++ == 0) e.cancel();
        },
      );
      time.elapse(const Duration(seconds: 2));
      expect(attempts, 2);
      expect(q.entries, isEmpty);
      final done = Completer<int>();
      final id = q.promise(
        () => done.future,
        loading: 'Loading',
        success: (i) => 'Result $i',
      );
      time.elapse(const Duration(hours: 1));
      expect(q.entry(id)?.type, ToastType.loading);
      done.complete(5);
      time.flushMicrotasks();
      expect(q.entry(id)?.title, 'Result 5');
      time.elapse(const Duration(seconds: 1));
      expect(q.entries, isEmpty);
      r.dispose();
    }),
  );
  test(
    'stale actions cannot dismiss a replacement, rejected actions are retryable',
    () async {
      final q = Toaster(), gate = Completer<void>();
      final id = q.show(
        'Working',
        action: ToastAction('Undo', run: () => gate.future),
      );
      final running = q.activate(id);
      expect(q.pending(id), isTrue);
      q.dismiss(id);
      q.show(
        'Replacement',
        id: id,
        action: ToastAction('Retry', run: () => throw StateError('offline')),
      );
      gate.complete();
      expect(await running, isFalse);
      expect(q.entry(id)?.title, 'Replacement');
      expect(await q.activate(id), isFalse);
      expect(q.error(id), isA<StateError>());
      expect(q.pending(id), isFalse);
    },
  );
}
