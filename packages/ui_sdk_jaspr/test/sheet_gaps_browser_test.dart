@TestOn('browser')
library;

// Jaspr's HTML elements are lowercase classes (label, form, option, a, b,
// i, p, s...), so short parameter names here shadow them on purpose.
// ignore_for_file: avoid_types_as_parameter_names

import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

@JS('Object.defineProperty')
external JSObject _define(JSObject obj, JSString key, JSObject descriptor);
@JS('Reflect.deleteProperty')
external bool _remove(JSObject obj, JSString key);

/// Lets layout, resize observers and post-frame callbacks run.
Future<void> settle([int frames = 6]) async {
  for (var i = 0; i < frames; i++) {
    await pumpEventQueue();
    await Future<void>.delayed(const Duration(milliseconds: 16));
  }
}

web.HTMLElement el(String id) =>
    web.document.getElementById(id) as web.HTMLElement;

/// The content's height, which the test changes with [resizeBody].
String? bodyHeight;
late void Function(String height) resizeBody;

Component body(String height) {
  bodyHeight ??= height;
  return StatefulBuilder(
    builder: (_, setState) {
      resizeBody = (next) => setState(() => bodyHeight = next);
      return div(id: 'body', attributes: {'style': 'height:$bodyHeight'}, []);
    },
  );
}

/// A bottom sheet sized by its content.
Component sheet(
  DrawerController<void, void> c,
  DrawerDriver driver, {
  List<Component> Function()? extra,
  String height = '400px',
}) => SdkDrawer<void, void>(
  id: 'sheet',
  title: 'Files',
  controller: c,
  driver: driver,
  handle: false,
  defaultParts: false,
  content: (_) => div([body(height), ...?extra?.call()]),
);

bool sliding(web.HTMLElement panel) => panel.getAnimations().toDart.any(
  (a) => a.isA<web.CSSTransition>() && a.playState == 'running',
);

void main() {
  setUp(() => bodyHeight = null);
  group('sheet-pointer-shrink', () {
    testClient(
      "a resting sheet whose content shrinks stays on the edge it's attached to",
      (tester) async {
        final c = DrawerController<void, void>();
        tester.pumpComponent(sheet(c, DrawerDriver.pointer));
        c.open();
        await settle();
        final panel = el('sheet');
        final before = c.extent;
        expect(
          panel.getBoundingClientRect().bottom,
          closeTo(web.window.innerHeight, 1),
        );
        resizeBody('200px');
        await settle();
        expect(c.extent, closeTo(before - 200, 1));
        expect(c.motion, isNull);
        expect(sliding(panel), isFalse, reason: 'No animation.');
        final rect = panel.getBoundingClientRect();
        expect(rect.height, closeTo(c.extent, 1));
        expect(rect.bottom, closeTo(web.window.innerHeight, 1));
      },
    );

    testClient(
      'a resting sheet whose content grows still slides to its new size',
      (tester) async {
        final c = DrawerController<void, void>();
        tester.pumpComponent(sheet(c, DrawerDriver.pointer, height: '200px'));
        c.open();
        await settle();
        final panel = el('sheet');
        final before = c.extent;
        expect(sliding(panel), isFalse);
        resizeBody('400px');
        await settle(2);
        expect(c.extent, closeTo(before + 200, 1));
        expect(c.motion?.from, closeTo(before, 1));
        expect(c.motion?.to, c.extent);
        expect(sliding(panel), isTrue, reason: 'It slides to its new size.');
        await Future<void>.delayed(const Duration(milliseconds: 800));
        expect(panel.getBoundingClientRect().height, closeTo(c.extent, 1));
      },
    );

    testClient(
      'a resting sheet that transitions its own size follows it without sliding',
      (tester) async {
        final c = DrawerController<void, void>();
        var height = '200px';
        late void Function(void Function()) update;
        tester.pumpComponent(
          SdkDrawer<void, void>(
            id: 'sheet',
            title: 'Files',
            controller: c,
            driver: DrawerDriver.pointer,
            handle: false,
            defaultParts: false,
            content: (_) => StatefulBuilder(
              builder: (_, setState) {
                update = setState;
                return div(
                  id: 'body',
                  attributes: {
                    'style': 'height:$height;transition:height 1s linear',
                  },
                  [],
                );
              },
            ),
          ),
        );
        c.open();
        await settle();
        final panel = el('sheet');
        final before = c.extent;
        update(() => height = '400px');
        await pumpEventQueue();
        await Future<void>.delayed(const Duration(milliseconds: 150));
        final midway = c.extent;
        expect(midway, greaterThan(before + 1));
        expect(midway, lessThan(before + 199));
        expect(c.motion, isNull, reason: 'It follows each frame.');
        expect(sliding(panel), isFalse, reason: 'No slide of its own.');
        final rect = panel.getBoundingClientRect();
        expect(rect.height, closeTo(c.extent, 2));
        expect(rect.bottom, closeTo(web.window.innerHeight, 1));
        await Future<void>.delayed(const Duration(milliseconds: 1000));
        await settle();
        expect(c.extent, closeTo(before + 200, 1));
        expect(panel.getBoundingClientRect().height, closeTo(c.extent, 1));
      },
    );

    testClient(
      'a resting sheet whose snap point goes as its content shrinks settles on the one left',
      (tester) async {
        const half = DrawerSnap.pixels(300), content = DrawerSnap.content();
        final snaps = <DrawerSnap>[];
        late void Function(void Function()) update;
        var points = const [half, content];
        tester.pumpComponent(
          StatefulBuilder(
            builder: (_, setState) {
              update = setState;
              return SdkPrimitive(
                definition: drawerPrimitive,
                options: SdkDrawerOptions.declarative(
                  id: 'sheet',
                  defaultOpen: true,
                  snapPoints: points,
                  defaultSnapPoint: half,
                  driver: DrawerDriver.pointer,
                  onSnapPointChange: (change) => snaps.add(change.value),
                ),
                builder: (instance) =>
                    SdkDrawerPart(handle: false, children: [body('400px')]),
              );
            },
          ),
        );
        await settle();
        final panel = el('sheet');
        expect(panel.getBoundingClientRect().height, closeTo(300, 1));
        resizeBody('200px');
        update(() => points = const [content]);
        await settle();
        expect(snaps, [content]);
        final rect = panel.getBoundingClientRect();
        expect(rect.height, lessThan(300));
        expect(rect.height, greaterThanOrEqualTo(200));
        expect(rect.bottom, closeTo(web.window.innerHeight, 1));
        expect(sliding(panel), isFalse, reason: 'No animation.');
      },
    );
  });

  group('sheet-refused-swipe', () {
    for (final (name, moves) in [
      ('a move', [90]),
      ('no move', <int>[]),
    ]) {
      testClient(
        'a press on a drag inside while the sheet settles open leaves it opening, after $name',
        (tester) async {
          final c = DrawerController<void, void>();
          final inner = PointerDragSession();
          tester.pumpComponent(
            sheet(
              c,
              DrawerDriver.pointer,
              extra: () => [
                div(
                  id: 'track',
                  attributes: {'style': 'height:40px'},
                  events: {
                    'pointerdown': (event) => inner.start(
                      event.currentTarget as web.HTMLElement,
                      event as web.PointerEvent,
                      onMove: (_) {},
                      onEnd: (_, _) {},
                    ),
                  },
                  [],
                ),
              ],
            ),
          );
          c.open();
          await pumpEventQueue();
          final dismissed = <bool>[];
          c.addListener(() {
            if (!c.isOpen) dismissed.add(true);
          });
          final snap = c.snap;
          void send(web.EventTarget target, String type, int y) =>
              target.dispatchEvent(
                web.PointerEvent(
                  type,
                  web.PointerEventInit(
                    bubbles: true,
                    cancelable: true,
                    composed: true,
                    pointerId: 4,
                    pointerType: 'mouse',
                    isPrimary: true,
                    button: 0,
                    buttons: type == 'pointerup' ? 0 : 1,
                    clientX: 20,
                    clientY: y,
                  ),
                ),
              );
          send(el('track'), 'pointerdown', 100);
          for (final y in moves) {
            send(web.document, 'pointermove', y);
            expect(c.dragging, isFalse);
          }
          send(web.document, 'pointerup', moves.lastOrNull ?? 100);
          await settle();
          expect(dismissed, isEmpty);
          expect(c.isOpen, isTrue);
          expect(c.snap, snap);
          expect(c.dragging, isFalse);
          // The same press on the sheet's own content drags it.
          send(el('body'), 'pointerdown', 100);
          send(web.document, 'pointermove', 140);
          expect(c.dragging, isTrue);
          send(web.document, 'pointercancel', 140);
        },
      );
    }
  });

  group('sheet-relayout-moving', () {
    web.HTMLElement viewport() =>
        web.document.querySelector('[data-slot=drawer-viewport]')!
            as web.HTMLElement;
    double surfaceTop() => el('sheet-surface').getBoundingClientRect().top;

    testClient(
      'a resize during the opening frames aims the open at the new size',
      (tester) async {
        final c = DrawerController<void, void>();
        tester.pumpComponent(
          sheet(c, DrawerDriver.scrollSnap, height: '200px'),
        );
        c.open();
        await pumpEventQueue();
        final opening = c.extent;
        resizeBody('300px');
        await settle();
        expect(c.isOpen, isTrue);
        expect(c.dragging, isFalse);
        expect(c.extent, greaterThan(opening));
        expect(c.extent, closeTo(c.resolve(c.snap), .5));
        expect(viewport().scrollTop, closeTo(c.extent, 1));
        expect(surfaceTop(), closeTo(web.window.innerHeight - c.extent, 1));
      },
    );

    testClient(
      'a resize that keeps the snap point where it was leaves the open as it is',
      (tester) async {
        final c = DrawerController<void, void>();
        tester.pumpComponent(sheet(c, DrawerDriver.scrollSnap));
        c.open();
        await settle();
        final extent = c.extent, top = viewport().scrollTop, snap = c.snap;
        var notified = 0;
        c.addListener(() => notified++);
        web.window.dispatchEvent(web.Event('resize'));
        await settle();
        expect(notified, 0);
        expect(c.extent, extent);
        expect(c.snap, snap);
        expect(c.dragging, isFalse);
        expect(viewport().scrollTop, top);
      },
    );

    Component primitiveSheet(bool dismissible) => SdkPrimitive(
      definition: drawerPrimitive,
      options: SdkDrawerOptions.declarative(
        id: 'sheet',
        defaultOpen: true,
        dismissible: dismissible,
        snapPoints: const [DrawerSnap.pixels(250)],
        driver: DrawerDriver.scrollSnap,
      ),
      builder: (instance) =>
          SdkDrawerPart(handle: false, children: [body('400px')]),
    );

    testClient(
      'a resize that moves where scrolling starts aims the open again',
      (tester) async {
        late void Function(void Function()) update;
        var dismissible = true;
        tester.pumpComponent(
          StatefulBuilder(
            builder: (_, setState) {
              update = setState;
              return primitiveSheet(dismissible);
            },
          ),
        );
        await settle();
        expect(viewport().scrollTop, closeTo(250, 1));
        update(() => dismissible = false);
        await settle();
        // Scrolling now starts just below the sheet's only detent, the room a
        // refused swipe gives into.
        expect(viewport().scrollTop, closeTo(24, 1));
        expect(surfaceTop(), closeTo(web.window.innerHeight - 250, 1));
        expect(el('sheet').hasAttribute('open'), isTrue);
      },
    );

    testClient('a resize at rest still settles where the sheet rests now', (
      tester,
    ) async {
      final c = DrawerController<void, void>();
      tester.pumpComponent(sheet(c, DrawerDriver.scrollSnap, height: '200px'));
      c.open();
      await settle();
      final snap = c.snap, before = c.extent;
      resizeBody('300px');
      await settle();
      expect(c.snap, snap);
      expect(c.dragging, isFalse);
      expect(c.extent, closeTo(before + 100, 1));
      expect(viewport().scrollTop, closeTo(c.extent, 1));
      expect(surfaceTop(), closeTo(web.window.innerHeight - c.extent, 1));
    });
  });

  group('sheet-rest-short-of-closed', () {
    testClient(
      'a sheet opened without dismissal and made dismissible stays open at its detent',
      (tester) async {
        late void Function(void Function()) update;
        var dismissible = false;
        DrawerController? controller;
        tester.pumpComponent(
          StatefulBuilder(
            builder: (_, setState) {
              update = setState;
              return SdkPrimitive(
                definition: drawerPrimitive,
                options: SdkDrawerOptions.declarative(
                  id: 'sheet',
                  defaultOpen: true,
                  dismissible: dismissible,
                  snapPoints: const [DrawerSnap.pixels(250)],
                  driver: DrawerDriver.scrollSnap,
                ),
                builder: (instance) {
                  controller = instance.api.drawer;
                  return SdkDrawerPart(
                    handle: false,
                    children: [body('400px')],
                  );
                },
              );
            },
          ),
        );
        await settle();
        final host =
            web.document.querySelector('[data-slot=drawer-viewport]')!
                as web.HTMLElement;
        expect(host.scrollTop, closeTo(24, 1));
        update(() => dismissible = true);
        await settle();
        expect(controller!.isOpen, isTrue);
        expect(controller!.extent, 250);
        // The closed stop now sits below the detent the sheet stays at.
        expect(host.scrollTop, closeTo(250, 1));
        expect(
          el('sheet-surface').getBoundingClientRect().top,
          closeTo(web.window.innerHeight - 250, 1),
        );
      },
    );
  });

  group('presentation', () {
    testClient('is decided again at each open', (tester) async {
      final c = PopoverController<void, void>();
      late void Function(void Function()) update;
      var presentation = PopupPresentation.popover;
      tester.pumpComponent(
        StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return SdkPopover<void, void>(
              id: 'p',
              label: 'Options',
              trigger: 'Open',
              controller: c,
              presentation: presentation,
              content: (_) => span([.text('Body')]),
            );
          },
        ),
      );
      c.open();
      await settle(2);
      expect(el('p').getAttribute('data-presentation'), 'popover');
      c.close();
      await settle(2);
      update(() => presentation = PopupPresentation.sheet);
      await settle(2);
      c.open();
      await settle(2);
      expect(el('p').getAttribute('data-presentation'), 'sheet');
      c.close();
    });

    testClient('an alert dialog has none', (tester) async {
      tester.pumpComponent(
        SdkPrimitive(
          definition: alertDialogPrimitive,
          options: const SdkDialogOptions.declarative(
            id: 'a',
            defaultOpen: true,
            presentation: PopupPresentation.sheet,
          ),
          builder: (instance) => SdkDialogPart(
            children: [
              SdkDomPart(
                slot: 'title',
                tag: 'h2',
                id: instance.parts.title.resolve(null).id,
                children: [Component.text('Delete?')],
              ),
            ],
          ),
        ),
      );
      await settle(2);
      final content = el('a');
      expect(content.getAttribute('role'), 'alertdialog');
      expect(content.hasAttribute('data-presentation'), isFalse);
      expect(content.querySelector('[data-slot=dialog-handle]'), isNull);
    });

    testClient(
      'a submenu presents like its root, without a viewport of its own',
      (tester) async {
        final c = SdkMenuController(const [
          MenuEntry(
            'more',
            'More',
            kind: MenuEntryKind.submenu,
            children: [MenuEntry('print', 'Print')],
          ),
        ]);
        tester.pumpComponent(
          SdkMenu(
            id: 'm',
            label: 'Tools',
            controller: c,
            presentation: PopupPresentation.sheet,
          ),
        );
        await pumpEventQueue();
        el('m-trigger').click();
        await settle(2);
        final layer = el('m-layer');
        expect(
          layer
              .querySelector('[data-menu-depth="0"]')!
              .getAttribute('data-presentation'),
          'sheet',
        );
        el('m-entry-more').click();
        await settle(2);
        final sub = layer.querySelector('[data-menu-depth="1"]')!;
        expect(sub.getAttribute('data-presentation'), 'sheet');
        expect(
          web.document.querySelectorAll('dialog').length,
          1,
          reason: "The submenu shows in its root's layer.",
        );
        expect(layer.querySelectorAll('[role=menu]').length, 1);
        c.setOpen(false);
        await settle(2);
      },
    );

    testClient("a combobox's input header shows only while its sheet is open", (
      tester,
    ) async {
      final c = ComboboxController(const [SelectOption('a', 'Alpha')]);
      tester.pumpComponent(
        SdkCombobox(
          id: 'c',
          label: 'Letters',
          controller: c,
          presentation: PopupPresentation.sheet,
        ),
      );
      await settle(2);
      expect(web.document.getElementById('c-sheet-input'), isNull);
      c.show();
      await settle(2);
      expect(web.document.getElementById('c-sheet-input'), isNotNull);
      c.dismiss();
      await settle(2);
      expect(web.document.getElementById('c-sheet-input'), isNull);
    });
  });

  group('scroll-lock-tap', () {
    late int clicks;
    late DialogController<void, void> parent, child;

    Future<void> mountModals(ClientTester tester, {bool nested = false}) async {
      final nav = web.window.navigator;
      _define(
        nav,
        'platform'.toJS,
        {'configurable': true, 'value': 'iPad'}.jsify()! as JSObject,
      );
      addTearDown(() => _remove(nav, 'platform'.toJS));
      clicks = 0;
      parent = DialogController<void, void>();
      child = DialogController<void, void>();
      Component action() => button(id: 'action', onClick: () => clicks++, [
        Component.element(
          tag: 'svg',
          id: 'icon',
          attributes: {'width': '10', 'height': '10'},
        ),
        .text('Action'),
      ]);
      tester.pumpComponent(
        SdkDialog<void, void>(
          id: 'parent',
          title: 'Parent',
          controller: parent,
          content: (_) => div([
            if (!nested) action(),
            SdkDialog<void, void>(
              id: 'child',
              title: 'Child',
              controller: child,
              content: (_) => div([if (nested) action()]),
            ),
          ]),
        ),
      );
      parent.open();
      await pumpEventQueue();
      if (nested) {
        child.open();
        await pumpEventQueue();
      }
    }

    bool touch(String type, int y, [String id = 'action']) {
      final e = web.Event(
        type,
        web.EventInit(bubbles: true, cancelable: true, composed: true),
      );
      final point = {'clientX': 10, 'clientY': y}.jsify();
      JSObject list(int length) => JSObject()
        ..setProperty('length'.toJS, length.toJS)
        ..setProperty('item'.toJS, ((int i) => point).toJS);
      e.setProperty('touches'.toJS, list(type == 'touchend' ? 0 : 1));
      e.setProperty('changedTouches'.toJS, list(1));
      web.document.getElementById(id)!.dispatchEvent(e);
      return e.defaultPrevented;
    }

    testClient("on iOS, a tap that doesn't move is left to the browser", (
      tester,
    ) async {
      await mountModals(tester);
      touch('touchstart', 10);
      expect(touch('touchend', 10), isFalse);
      expect(clicks, 0);
    });

    testClient('on iOS, a wobbling tap clicks once with two modals open', (
      tester,
    ) async {
      await mountModals(tester, nested: true);
      expect(el('child').hasAttribute('data-scroll-guard'), isTrue);
      touch('touchstart', 10);
      touch('touchmove', 12);
      expect(touch('touchend', 12), isTrue);
      expect(clicks, 1);
    });

    testClient(
      "on iOS, a wobbling tap on an icon in a modal's button still clicks",
      (tester) async {
        await mountModals(tester);
        touch('touchstart', 10, 'icon');
        touch('touchmove', 12, 'icon');
        expect(touch('touchend', 12, 'icon'), isTrue);
        expect(clicks, 1);
      },
    );
  });
}
