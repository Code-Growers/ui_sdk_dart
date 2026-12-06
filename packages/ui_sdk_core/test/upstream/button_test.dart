import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream button.test.ts cases. Upstream announces
/// through a global announcer; Dart exposes the due announcement on the root
/// part for the renderer's live region.
void main() {
  PrimitiveInstance<SdkButtonOptions, bool, ButtonApi, ButtonParts> create(
    SdkButtonOptions options,
  ) => buttonPrimitive.create(options);

  group('button', () {
    test(
      'the next press clears the last error, and a success keeps it clear',
      () async {
        var fail = true;
        final instance = create(
          SdkButtonOptions(
            action: () => fail ? Future.error('offline') : Future.value(),
          ),
        );
        addTearDown(instance.dispose);
        ButtonRootState root() => instance.parts.root.resolve(null);
        await instance.api.press();
        expect(root().error, 'offline');
        fail = false;
        final done = instance.api.press();
        expect((root().pending, root().error), (true, null));
        await done;
        expect((root().pending, root().error), (false, null));
      },
    );

    test('a handler that throws sets the error without going pending', () {
      final instance = create(SdkButtonOptions(action: () => throw 'broken'));
      addTearDown(instance.dispose);
      instance.api.press();
      final root = instance.parts.root.resolve(null);
      expect((root.pending, root.error), (false, 'broken'));
    });
  });

  test(
    'a failed action keeps its error in strict mode instead of throwing',
    () async {
      SdkDevtools.strict = true;
      SdkDevtools.output = (_) {};
      addTearDown(() {
        SdkDevtools.strict = false;
        SdkDevtools.output = null;
      });
      final thrown = create(SdkButtonOptions(action: () => throw 'broken'));
      addTearDown(thrown.dispose);
      thrown.api.press();
      final rejected = create(
        SdkButtonOptions(action: () => Future.error('Offline')),
      );
      addTearDown(rejected.dispose);
      await rejected.api.press();
      expect(thrown.parts.root.resolve(null).error, 'broken');
      final root = rejected.parts.root.resolve(null);
      expect((root.pending, root.error), (false, 'Offline'));
    },
  );

  group('pending announcement', () {
    ({
      PrimitiveInstance<SdkButtonOptions, bool, ButtonApi, ButtonParts>
      instance,
      void Function() finish,
    })
    slowButton([SdkButtonOptions options = const SdkButtonOptions()]) {
      final work = Completer<void>();
      final instance = create(
        SdkButtonOptions(
          action: () => work.future,
          disabled: options.disabled,
          focusableWhenDisabled: options.focusableWhenDisabled,
          pendingAnnouncement: options.pendingAnnouncement,
        ),
      );
      instance.api.press();
      return (instance: instance, finish: work.complete);
    }

    String? said(
      PrimitiveInstance<SdkButtonOptions, bool, ButtonApi, ButtonParts> i,
    ) => i.parts.root.resolve(null).announcement;

    test('says nothing before a second, then Loading once', () {
      fakeAsync((time) {
        final (:instance, :finish) = slowButton();
        time.elapse(const Duration(milliseconds: 999));
        expect(said(instance), isNull);
        time.elapse(const Duration(milliseconds: 1));
        expect(said(instance), 'Loading');
        time.elapse(const Duration(seconds: 5));
        expect(said(instance), 'Loading');
        finish();
        time.flushMicrotasks();
        expect(said(instance), isNull);
        instance.dispose();
      });
    });

    test('an action that settles within a second says nothing', () {
      fakeAsync((time) {
        final (:instance, :finish) = slowButton();
        final heard = <String?>[];
        instance.context.addListener(() => heard.add(said(instance)));
        time.elapse(const Duration(milliseconds: 500));
        finish();
        time.elapse(const Duration(seconds: 2));
        expect(heard.whereType<String>(), isEmpty);
        instance.dispose();
      });
    });

    test('a button that leaves the page while pending says nothing', () {
      fakeAsync((time) {
        final (:instance, finish: _) = slowButton();
        final heard = <String?>[];
        instance.context.addListener(() => heard.add(said(instance)));
        instance.dispose();
        time.elapse(const Duration(seconds: 2));
        expect(heard.whereType<String>(), isEmpty);
        expect(time.pendingTimers, isEmpty);
      });
    });

    test(
      'pendingAnnouncement replaces the text, and an empty one says nothing',
      () {
        fakeAsync((time) {
          final a = slowButton(
            const SdkButtonOptions(pendingAnnouncement: 'Chargement'),
          );
          final b = slowButton(const SdkButtonOptions(pendingAnnouncement: ''));
          time.elapse(const Duration(seconds: 1));
          expect(said(a.instance), 'Chargement');
          expect(said(b.instance) ?? '', isEmpty);
          a.instance.dispose();
          b.instance.dispose();
        });
      },
    );

    test(
      'a pending button is aria-disabled until it settles, without the native attribute',
      () async {
        final (:instance, :finish) = slowButton();
        addTearDown(instance.dispose);
        var root = instance.parts.root.resolve(null);
        // Renderers map pending to aria-disabled and keep the control
        // focusable rather than natively disabled.
        expect(
          (root.pending, root.disabled, root.focusable),
          (true, false, true),
        );
        finish();
        await pumpEventQueue();
        root = instance.parts.root.resolve(null);
        expect((root.pending, root.disabled), (false, false));
      },
    );

    test(
      'a button disabled anyway stays aria-disabled after it settles',
      () async {
        final (:instance, :finish) = slowButton(
          const SdkButtonOptions(focusableWhenDisabled: true),
        );
        addTearDown(instance.dispose);
        instance.updateOptions(
          SdkButtonOptions(
            action: instance.context.options.action,
            focusableWhenDisabled: true,
            disabled: true,
          ),
        );
        finish();
        await pumpEventQueue();
        final root = instance.parts.root.resolve(null);
        expect(
          (root.pending, root.disabled, root.focusable),
          (false, true, true),
        );
      },
    );
  });
}
