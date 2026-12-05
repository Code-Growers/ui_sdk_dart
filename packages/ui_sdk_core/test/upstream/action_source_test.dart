import 'dart:async';

import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

// Ported from upstream packages/core/test/action-source.test.ts. Rows the
// renderers and other kernel tests already cover are cited in
// docs/parity/infra.md.

// An action that records who pressed it and waits until the test lets it finish.
({
  Future<void> Function() run,
  List<ChangeSource> sources,
  void Function() finish,
})
_waitingAction() {
  final sources = <ChangeSource>[];
  final done = Completer<void>();
  return (
    run: () {
      sources.add(currentChangeSource);
      return done.future;
    },
    sources: sources,
    finish: done.complete,
  );
}

void main() {
  test(
    "a toast's action and close buttons hear how they were pressed, and the toast closes with that source",
    () async {
      final toaster = Toaster();
      final region = toastRegionPrimitive.create(
        SdkToastRegionOptions(toaster: toaster),
      );
      addTearDown(region.dispose);
      final dismissals = <ChangeSource>[];
      void onDismiss(ValueChange<String, ToastDismissReason> _) =>
          dismissals.add(currentChangeSource);
      final own = _waitingAction(), closing = _waitingAction();
      final undone = toaster.show(
        'Deleted',
        persistent: true,
        action: ToastAction('Undo', run: own.run),
        onDismiss: onDismiss,
      );
      final saved = toaster.show(
        'Saved',
        persistent: true,
        cancel: ToastAction('Close', run: closing.run),
        onDismiss: onDismiss,
      );

      withChangeSource(
        ChangeSource.agent,
        () => region.parts.action.resolve(undone).press(),
      );
      withChangeSource(
        ChangeSource.keyboard,
        () => region.parts.close.resolve(saved).press(),
      );
      expect(
        [...own.sources, ...closing.sources],
        [ChangeSource.agent, ChangeSource.keyboard],
      );
      expect(dismissals, isEmpty);
      own.finish();
      closing.finish();
      await pumpEventQueue();
      expect(dismissals, [ChangeSource.agent, ChangeSource.keyboard]);
      expect(toaster.entries, isEmpty);
    },
  );
}
