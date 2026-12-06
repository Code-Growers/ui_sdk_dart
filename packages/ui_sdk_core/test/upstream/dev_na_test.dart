import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream dev.test.ts, production.test.ts and
/// debug-production.test.ts cases. Dart's devtools run while asserts are on
/// and do nothing in a release build.
class _Event {
  _Event();
  bool defaultPrevented = false;
  void preventDefault() => defaultPrevented = true;
}

void main() {
  late List<DevEvent> events;
  late List<String> warnings;

  setUp(() {
    events = [];
    warnings = [];
    SdkDevtools.reset();
    SdkDevtools.hook = events.add;
    SdkDevtools.output = warnings.add;
  });
  tearDown(() {
    SdkDevtools.hook = null;
    SdkDevtools.output = null;
    SdkDevtools.debugBuildOverride = null;
    SdkDevtools.reset();
  });

  PrimitiveInstance<SdkPopoverOptions, bool, PopoverApi, PopoverParts> popover(
    SdkPopoverOptions options,
  ) => popoverPrimitive.create(options);

  group('devtools hook', () {
    test('hears instances and every change, with its reason and source', () {
      final instance = popover(const SdkPopoverOptions.declarative(id: 'p1'));
      instance.api.open();
      instance.api.controller.close(reason: PopupReason.closePress);
      instance.dispose();
      expect(events.map((e) => e.type), [
        'instance',
        'change',
        'change',
        'instance',
      ]);
      final change = events[1];
      expect(
        [
          change.component,
          change.id,
          change.key,
          change.value,
          change.reason,
          change.source,
          change.canceled,
          change.controlled,
        ],
        [
          'popover',
          'p1',
          'open',
          true,
          'imperative',
          ChangeSource.programmatic,
          false,
          false,
        ],
      );
      expect(events[2].reason, 'close-press');
      expect([events[3].action, events[3].id], ['destroy', 'p1']);
    });

    test('hears a commit, with its reason and source', () {
      final slider = SliderController(initial: const [0])..devId = 's1';
      slider.move(0, 60, SliderReason.drag);
      slider.commit(0, SliderReason.drag);
      final commits = events.where((e) => e.type == 'commit').toList();
      expect(commits, hasLength(1));
      expect(
        [
          commits.single.component,
          commits.single.id,
          commits.single.key,
          commits.single.value,
          commits.single.reason,
          commits.single.source,
        ],
        [
          'slider',
          's1',
          'value',
          [60.0],
          'drag',
          ChangeSource.programmatic,
        ],
      );
    });

    test(
      "hears a button's action going pending and failing, which no one can refuse",
      () async {
        final instance = buttonPrimitive.create(
          SdkButtonOptions(
            id: 'b1',
            action: () => Future<void>.error(Exception('Offline')),
          ),
        );
        addTearDown(instance.dispose);
        await instance.api.press();
        expect(
          [
            for (final e in events.where((e) => e.type == 'change'))
              [
                e.key,
                '${e.value}',
                e.reason,
                e.source!.name,
                e.canceled,
                e.controlled,
              ],
          ],
          [
            ['pending', 'true', 'action', 'programmatic', false, false],
            ['pending', 'false', 'action', 'programmatic', false, false],
            [
              'error',
              'Exception: Offline',
              'action',
              'programmatic',
              false,
              false,
            ],
          ],
        );
      },
    );

    test(
      'details.event.preventDefault() in a change callback warns once that the change went on',
      () {
        final instance = popover(
          SdkPopoverOptions.declarative(
            id: 'p5',
            onOpenChange: (change) => (change.event as _Event).preventDefault(),
          ),
        );
        addTearDown(instance.dispose);
        final c = instance.api.controller;
        withChangeEvent(
          _Event(),
          () => c.open(reason: PopupReason.triggerPress),
        );
        withChangeEvent(
          _Event(),
          () => c.close(reason: PopupReason.triggerPress),
        );
        expect(instance.api.isOpen, isFalse);
        expect(warnings, [
          contains(
            "popover#p5: `details.event.preventDefault()` in `onOpenChange` stopped the browser's default, not the change.",
          ),
        ]);
      },
    );

    test("details.cancel() with the event's preventDefault() doesn't warn", () {
      final instance = popover(
        SdkPopoverOptions.declarative(
          id: 'p6',
          onOpenChange: (change) {
            (change.event as _Event).preventDefault();
            change.cancel();
          },
        ),
      );
      addTearDown(instance.dispose);
      withChangeEvent(
        _Event(),
        () => instance.api.controller.open(reason: PopupReason.triggerPress),
      );
      expect(instance.api.isOpen, isFalse);
      expect(warnings, isEmpty);
    });

    test('the console view lists changes by component', () {
      final instance = popover(const SdkPopoverOptions.declarative(id: 'p2'));
      addTearDown(instance.dispose);
      instance.api.open();
      expect(SdkDevtools.changes(id: 'p2'), hasLength(1));
    });

    test(
      'a controlled value the owner never passes back warns once, naming the instance',
      () {
        fakeAsync((async) {
          final instance = popover(
            const SdkPopoverOptions.declarative(id: 'p3', open: false),
          );
          instance.api.open();
          async.elapse(const Duration(milliseconds: 1500));
          expect(warnings, hasLength(1));
          expect(
            warnings.single,
            contains(
              'popover#p3: asked to open (`imperative`, `programmatic`)',
            ),
          );
          instance.dispose();
        });
      },
    );

    test(
      "a controlled value passed back after a slow navigation doesn't warn",
      () {
        fakeAsync((async) {
          final instance = popover(
            const SdkPopoverOptions.declarative(id: 'p5', open: false),
          );
          instance.api.open();
          async.elapse(const Duration(milliseconds: 600));
          instance.updateOptions(
            const SdkPopoverOptions.declarative(id: 'p5', open: true),
          );
          async.elapse(const Duration(milliseconds: 1500));
          expect(warnings, isEmpty);
          instance.dispose();
        });
      },
    );

    test("a controlled value passed back doesn't warn", () {
      fakeAsync((async) {
        final instance = popover(
          const SdkPopoverOptions.declarative(id: 'p4', open: false),
        );
        instance.api.open();
        instance.updateOptions(
          const SdkPopoverOptions.declarative(id: 'p4', open: true),
        );
        async.elapse(const Duration(milliseconds: 1500));
        expect(warnings, isEmpty);
        instance.dispose();
      });
    });

    test(
      "a controlled value passed back and changed again before the check doesn't warn",
      () {
        fakeAsync((async) {
          final instance = popover(
            const SdkPopoverOptions.declarative(id: 'p5', open: false),
          );
          instance.api.open();
          instance.updateOptions(
            const SdkPopoverOptions.declarative(id: 'p5', open: true),
          );
          async.elapse(const Duration(milliseconds: 50));
          instance.updateOptions(
            const SdkPopoverOptions.declarative(id: 'p5', open: false),
          );
          async.elapse(const Duration(milliseconds: 500));
          expect(warnings, isEmpty);
          instance.dispose();
        });
      },
    );
  });

  group('production builds', () {
    test('have no devtools hook, console view or warnings', () {
      SdkDevtools.debugBuildOverride = false;
      final instance = popover(const SdkPopoverOptions.declarative(id: 'p7'));
      instance.api.open();
      SdkDevtools.warn('ignored', component: 'popover', id: 'p7');
      instance.dispose();
      expect(events, isEmpty);
      expect(SdkDevtools.changes(), isEmpty);
      expect(warnings, isEmpty);
    });

    test('development builds have them', () {
      // `dart test` runs with asserts on, a development build.
      expect(SdkDevtools.enabled, isTrue);
      final instance = popover(const SdkPopoverOptions.declarative(id: 'p8'));
      instance.api.open();
      instance.dispose();
      expect(events, isNotEmpty);
      expect(SdkDevtools.changes(id: 'p8'), isNotEmpty);
    });
  });

  test("in a production build, a button's debug logs nothing", () async {
    SdkDevtools.debugBuildOverride = false;
    final printed = <String>[];
    await runZoned(
      () async {
        final instance = buttonPrimitive.create(
          SdkButtonOptions(id: 'b', debug: true, action: () => Future.value()),
        );
        await instance.api.press();
        instance.dispose();
      },
      zoneSpecification: ZoneSpecification(
        print: (_, _, _, line) => printed.add(line),
      ),
    );
    expect(printed, isEmpty);
    expect(warnings, isEmpty);
  });
}
