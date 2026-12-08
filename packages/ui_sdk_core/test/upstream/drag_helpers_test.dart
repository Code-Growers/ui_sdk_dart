import 'package:fake_async/fake_async.dart';
import 'package:test/test.dart';
import 'package:ui_sdk_core/src/draft_move.dart';

/// Ports of the pinned upstream drag-helpers.test.ts `settleDraft` cases.
/// Dart's [DraftMove] is the shared rule that reorder, transfer and their
/// renderers use for the displayed draft after a drop.
void main() {
  group('settleDraft', () {
    test(
      'clears now when the value already changed, like an uncontrolled store',
      () {
        final draft = DraftMove<String, String>(
          (draft) => draft,
          (a, b) => a == b,
        )..current = 'ba';
        expect(
          draft.drop(
            changed: true,
            controlled: false,
            commit: () => true,
            cancel: () {},
            refresh: () {},
          ),
          isTrue,
        );
        expect(draft.current, isNull);
      },
    );

    test('keeps the draft until a controlled value arrives', () {
      fakeAsync((time) {
        final draft = DraftMove<String, String>(
          (draft) => draft,
          (a, b) => a == b,
        )..current = 'ba';
        draft.drop(
          changed: true,
          controlled: true,
          commit: () => true,
          cancel: () {},
          refresh: () {},
        );
        expect(draft.current, isNull);
        expect(draft.shown('ab'), 'ba');
        draft.ownerUpdated('ba', () {});
        expect(draft.shown('ab'), 'ab');
        expect(draft.current, isNull);
        time.flushTimers();
      });
    });

    test(
      'clears a second later when the parent keeps the old value, and only once',
      () {
        fakeAsync((time) {
          var refreshes = 0;
          final draft = DraftMove<String, String>(
            (draft) => draft,
            (a, b) => a == b,
          )..current = 'ba';
          draft.drop(
            changed: true,
            controlled: true,
            commit: () => true,
            cancel: () {},
            refresh: () => refreshes++,
          );
          expect(refreshes, 0);
          time.elapse(Duration.zero);
          expect(refreshes, 0);
          expect(draft.shown('ab'), 'ba');
          time.elapse(const Duration(seconds: 1));
          expect(refreshes, 1);
          expect(draft.shown('ab'), 'ab');
          time.elapse(const Duration(seconds: 1));
          expect(refreshes, 1);
        });
      },
    );
  });
}
