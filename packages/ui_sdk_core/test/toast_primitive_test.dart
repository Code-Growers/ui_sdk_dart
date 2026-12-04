import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('a toast region times out toasts unless paused and runs actions', () {
    fakeAsync((async) {
      final toaster = Toaster();
      final instance = toastRegionPrimitive.create(
        SdkToastRegionOptions(toaster: toaster, maxVisible: 2),
      );
      final parts = instance.parts, api = instance.api;
      api.attach();
      final work = Completer<void>();
      toaster.show('Second', id: 'two', duration: const Duration(seconds: 2));
      toaster.show('Third', id: 'three', duration: const Duration(seconds: 2));
      toaster.show(
        'Saved',
        id: 'saved',
        description: 'All changes',
        duration: const Duration(seconds: 2),
        action: ToastAction('Undo', run: () => work.future),
      );
      async.flushMicrotasks();
      expect(instance.context.state, ['saved', 'three']);
      expect(parts.title.resolve('saved'), (id: 'saved-title', text: 'Saved'));

      parts.region.resolve(null).pause('hover');
      expect(parts.region.resolve(null).expanded, isTrue);
      async.elapse(const Duration(seconds: 3));
      expect(toaster.entries, hasLength(3), reason: 'Paused.');
      parts.region.resolve(null).resume('hover');

      parts.action.resolve('saved').press();
      async.flushMicrotasks();
      expect(parts.root.resolve('saved').pending, isTrue);
      async.elapse(const Duration(seconds: 1));
      expect(parts.region.resolve(null).announcement, 'Loading');
      work.complete();
      async.flushMicrotasks();
      expect(toaster.entry('saved'), isNull);
      expect(parts.root.resolve('saved').leaving, isTrue);
      parts.root.resolve('saved').finishExit();
      async.elapse(const Duration(seconds: 3));
      expect(toaster.entries, isEmpty);
      instance.dispose();
    });
  });

  test('a swipe past the threshold dismisses a toast', () {
    final toaster = Toaster()..show('Hi', id: 'hi', persistent: true);
    final instance = toastRegionPrimitive.create(
      SdkToastRegionOptions(toaster: toaster),
    );
    addTearDown(instance.dispose);
    final root = instance.parts.root.resolve('hi');
    expect(root.swipe(10, 0, vx: 0, vy: 0), isFalse);
    expect(root.swipe(60, 0, vx: 0, vy: 0), isTrue);
    expect(toaster.entries, isEmpty);
  });
}
