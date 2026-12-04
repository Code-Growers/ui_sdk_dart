import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('an avatar shows its fallback until the current source loads', () {
    fakeAsync((async) {
      final statuses = <AvatarStatus>[];
      final instance = avatarPrimitive.create(
        SdkAvatarOptions(
          fallbackDelay: const Duration(milliseconds: 300),
          onLoadingStatusChange: (status, _) => statuses.add(status),
        ),
      );
      final parts = instance.parts;
      final late = instance.mountPart('fallback')
        ..update(const {}, const {'delay': 600}, const {});
      expect(parts.fallback.resolve(null).visible, isFalse);
      async.elapse(const Duration(milliseconds: 300));
      expect(parts.fallback.resolve(null).visible, isTrue);
      expect(
        parts.fallback.resolve(const Duration(milliseconds: 600)).visible,
        isFalse,
      );
      async.elapse(const Duration(milliseconds: 300));
      expect(
        parts.fallback.resolve(const Duration(milliseconds: 600)).visible,
        isTrue,
      );

      final image = parts.image.resolve(null);
      image.source(hasImage: true);
      expect(instance.context.state, AvatarStatus.loading);
      final stale = parts.image.resolve(null);
      image.source(hasImage: true);
      stale.settle(loaded: true);
      expect(parts.image.resolve(null).visible, isTrue);
      expect(parts.fallback.resolve(null).visible, isFalse);
      parts.image.resolve(null).source(hasImage: true, loaded: false);
      expect(statuses, [
        AvatarStatus.loading,
        AvatarStatus.loaded,
        AvatarStatus.error,
      ]);
      expect(parts.fallback.resolve(null).visible, isTrue);
      late.dispose();
      instance.dispose();
    });
  });

  test('a button holds a pending action and announces it', () {
    fakeAsync((async) {
      final work = Completer<void>();
      var presses = 0;
      final registry = ObservationRegistry();
      final instance = buttonPrimitive.create(
        SdkButtonOptions(
          action: () {
            presses++;
            return work.future;
          },
          pendingAnnouncement: 'Saving',
        ),
        observer: registry,
        label: 'Save',
      );
      final parts = instance.parts;
      expect(registry.snapshot().single.actions, contains('press'));
      parts.root.resolve(null).press();
      async.flushMicrotasks();
      var root = parts.root.resolve(null);
      expect((root.pending, root.announcement), (true, null));
      root.press();
      expect(presses, 1, reason: 'Presses wait for the action.');
      expect(registry.snapshot().single.actions, isEmpty);
      async.elapse(const Duration(seconds: 1));
      expect(parts.root.resolve(null).announcement, 'Saving');
      work.complete();
      async.flushMicrotasks();
      root = parts.root.resolve(null);
      expect((root.pending, root.announcement), (false, null));

      instance.context.setFormDisabled(true);
      parts.root.resolve(null).press();
      expect(presses, 1);
      expect(parts.root.resolve(null).focusable, isFalse);
      instance.dispose();
    });
  });
}
