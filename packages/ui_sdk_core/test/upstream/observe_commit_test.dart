import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

// Ported from upstream packages/core/test/observe.test.ts, "createCommit
// fires on<Key>Commit with the reason, the event, the source and what else
// it's given". Dart has no generic createCommit: each primitive's typed
// commit callback carries them, here a slider's, whose extra is its thumb.
void main() {
  test(
    "createCommit fires on<Key>Commit with the reason, the event, the source and what else it's given",
    () {
      final commits =
          <
            ({
              List<double> value,
              SliderReason reason,
              Object? event,
              ChangeSource source,
              int? thumb,
            })
          >[];
      final volume = SliderController(
        initial: [0],
        onCommit: (change) => commits.add((
          value: change.value,
          reason: change.reason,
          event: change.event,
          source: currentChangeSource,
          thumb: change.thumb,
        )),
      );
      withChangeSource(ChangeSource.mouse, () {
        final drag = SliderDrag(volume, 10);
        drag.update(30);
        drag.finish();
      });
      expect(commits, hasLength(1));
      expect(commits.single.value, [30]);
      expect(commits.single.reason, SliderReason.drag);
      expect(commits.single.event, isNull);
      expect(commits.single.source, ChangeSource.mouse);
      expect(commits.single.thumb, 0);
    },
  );
}
