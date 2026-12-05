import 'dart:async';

import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream history.test.ts and history-live.test.ts
/// cases where a person edits while the page's `allow` decides on an undo or
/// a seek. Dart's [SdkHistory] asks through its own `allow` in
/// [SdkHistory.undoSourceAsync] and [SdkHistory.seekAsync], which return the
/// entries they couldn't restore, as upstream's undoSource and seek do.
void main() {
  // Whether `allow` holds its answer until [release] completes.
  late bool waiting;
  late Completer<void> started, release;
  setUp(() {
    waiting = false;
    started = Completer<void>();
    release = Completer<void>();
  });

  Future<bool> allow(AgentComponent _, AgentStep _) async {
    if (waiting) {
      if (!started.isCompleted) started.complete();
      await release.future;
    }
    return true;
  }

  group('history', () {
    for (final operation in ['undo', 'seek']) {
      for (final target in ['same control', 'another control', 'no edit']) {
        test(
          '$operation preserves a human edit to $target while permission is pending',
          () async {
            final registry = ObservationRegistry();
            final history = SdkHistory(registry, coalesce: false, allow: allow);
            final first = inputPrimitive.create(
              const SdkInputOptions.declarative(defaultValue: 'initial'),
              observer: registry,
              label: 'First',
            );
            final second = inputPrimitive.create(
              const SdkInputOptions.declarative(defaultValue: 'untouched'),
              observer: registry,
              label: 'Second',
            );
            addTearDown(() {
              if (!release.isCompleted) release.complete();
              history.dispose();
              first.dispose();
              second.dispose();
            });
            final set = await registry.act([
              AgentStep('First', 'setValue', ['agent']),
            ], allow: allow);
            expect(set.ok, isTrue, reason: set.message);
            waiting = true;
            final work = operation == 'undo'
                ? history.undoSourceAsync(ChangeSource.agent)
                : history.seekAsync(0);
            await started.future;
            if (target != 'no edit') {
              final edited = target == 'same control' ? first : second;
              withChangeSource(
                ChangeSource.keyboard,
                () => edited.api.setValue('human'),
              );
              expect(edited.api.value, 'human');
            }
            release.complete();
            final failed = await work;
            expect(
              first.api.value,
              target == 'same control' ? 'human' : 'initial',
            );
            expect(
              second.api.value,
              target == 'another control' ? 'human' : 'untouched',
            );
            expect(failed, hasLength(target == 'same control' ? 1 : 0));
            if (target == 'same control' && operation == 'undo') {
              expect(history.entries.first.reverted, isFalse);
            }
            if (target != 'no edit') {
              expect(
                history.entries.any(
                  (entry) =>
                      entry.source == ChangeSource.keyboard &&
                      entry.value == 'human',
                ),
                isTrue,
              );
            }
            waiting = false;
            final later = await registry.act([
              AgentStep('First', 'setValue', ['later']),
            ], allow: allow);
            expect(later.ok, isTrue, reason: later.message);
            expect(first.api.value, 'later');
          },
        );
      }
    }
  });

  group('history-live', () {
    // Dart's number input settles every change, so the unfinished edit, like
    // a held arrow key's, comes from a renderer staging it on the control.
    for (final operation in ['undo', 'seek']) {
      for (final edited in [false, true]) {
        test(
          '$operation preserves an unfinished human edit with default coalescing: $edited',
          () async {
            final registry = ObservationRegistry();
            final history = SdkHistory(registry, allow: allow);
            final changes = <ObservedChange>[];
            final stop = registry.observe(changes.add, live: true);
            num value = 1;
            late final ObservedControl count;
            void write(num next, String reason, {bool step = false}) {
              final previous = value;
              value = next;
              count.change('value', previous, next, reason, step: step);
            }

            count = registry.attach(
              'number-input',
              label: 'Count',
              read: () => {'value': value},
              actions: () => {
                'setValue': (args) {
                  if (args case [final num next]) write(next, 'imperative');
                  return true;
                },
              },
              restore: (key, expected, next) {
                if (key != 'value' || value != expected || next is! num) {
                  return false;
                }
                write(next, 'restore');
                return true;
              },
            );
            addTearDown(() {
              if (!release.isCompleted) release.complete();
              history.dispose();
              stop();
              count.detach();
            });
            final set = await registry.act([
              AgentStep('Count', 'setValue', [2]),
            ], allow: allow);
            expect(set.ok, isTrue, reason: set.message);
            waiting = true;
            final work = operation == 'undo'
                ? history.undoSourceAsync(ChangeSource.agent)
                : history.seekAsync(0);
            await started.future;
            if (edited) {
              withChangeSource(
                ChangeSource.keyboard,
                () => write(3, 'step-key', step: true),
              );
              expect(value, 3);
              expect(
                (changes.last.source, changes.last.key, changes.last.value),
                (ChangeSource.keyboard, 'value', 3),
              );
              expect(history.entries, hasLength(1));
            }
            release.complete();
            expect(await work, hasLength(edited ? 1 : 0));
            expect(value, edited ? 3 : 1);
            if (operation == 'undo') {
              expect(history.entries.first.reverted, !edited);
            } else {
              expect(history.position, edited ? 1 : 0);
            }
            waiting = false;
            final later = await registry.act([
              AgentStep('Count', 'setValue', [4]),
            ], allow: allow);
            expect(later.ok, isTrue, reason: later.message);
            expect(value, 4);
          },
        );
      }
    }
  });
}
