@TestOn('browser')
library;

import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

import 'viewport_fixture.dart';

Future<void> _frame() {
  final frame = Completer<void>();
  web.window.requestAnimationFrame(((double _) => frame.complete()).toJS);
  return frame.future;
}

@JS('Object.defineProperty')
external JSObject _define(JSObject obj, JSString key, JSObject descriptor);
@JS('Reflect.deleteProperty')
external bool _remove(JSObject obj, JSString key);

void main() {
  testClient(
    'opening a modal preserves the scrollbar gutter measured before the render',
    (tester) async {
      final root = web.document.documentElement! as web.HTMLElement;
      final originalWidth = root.style.getPropertyValue('--scrollbar-width');
      void gutter(int width) {
        _define(
          root,
          'clientWidth'.toJS,
          {
                'configurable': true,
                'value': web.window.innerWidth - width,
              }.jsify()!
              as JSObject,
        );
      }

      addTearDown(() => _remove(root, 'clientWidth'.toJS));
      final c = DialogController<void, void>(controlledOpen: false);
      tester.pumpComponent(
        SdkDialog<void, void>(
          id: 'scroll-lock',
          title: 'Details',
          controller: c,
          content: (_) => span([]),
        ),
      );
      await pumpEventQueue();
      gutter(17);
      c.syncOpen(true);
      gutter(0);
      await pumpEventQueue();
      expect(
        (web.document.getElementById(
          'scroll-lock',
        ) as web.HTMLDialogElement).open,
        isTrue,
      );
      expect(
        double.parse(
          root.style.getPropertyValue('--scrollbar-width').replaceAll('px', ''),
        ),
        17,
      );
      c.syncOpen(false);
      await pumpEventQueue();
      expect(root.style.getPropertyValue('--scrollbar-width'), originalWidth);
      c.syncOpen(true);
      await pumpEventQueue();
      expect(root.style.getPropertyValue('--scrollbar-width'), originalWidth);
      c.syncOpen(false);
    },
  );
  for (final initialInset in [0, 100]) {
    testClient(
      'controlled sheet measures the viewport before render (initial inset $initialInset)',
      (tester) async {
        final measure = overrideVisualViewport();
        final height = web.window.innerHeight;
        final visual = web.window.visualViewport!;
        final dialog = DialogController<void, void>(controlledOpen: false);
        tester.pumpComponent(
          SdkDialog<void, void>(
            id: 'measured',
            title: 'Edit',
            controller: dialog,
            presentation: PopupPresentation.sheet,
            content: (_) => input(),
          ),
        );
        await pumpEventQueue();
        measure(initialInset, 0);
        dialog.syncOpen(true);
        // The owner renders other content in this task, before the popup mounts.
        _define(
          visual,
          'height'.toJS,
          {'configurable': true, 'value': height - 160}.jsify()! as JSObject,
        );
        await pumpEventQueue();
        final panel =
            web.document.getElementById('measured') as web.HTMLDialogElement;
        expect(panel.open, isTrue);
        expect(
          panel.style.getPropertyValue('--keyboard-inset'),
          initialInset == 0 ? '0px' : '160px',
        );
        measure(140, 0);
        await pumpEventQueue();
        expect(panel.style.getPropertyValue('--keyboard-inset'), '140px');
        dialog.syncOpen(false);
      },
    );
  }

  for (final (platform, points, intercept) in [
    ('iPhone', 5, true),
    ('MacIntel', 5, true),
    ('MacIntel', 0, false),
  ]) {
    testClient(
      'sheet touches focus fields without page scrolling on $platform with $points touch points',
      (tester) async {
        final navigator = web.window.navigator;
        for (final entry in {
          'platform': platform,
          'maxTouchPoints': points,
        }.entries) {
          _define(
            navigator,
            entry.key.toJS,
            {'configurable': true, 'value': entry.value}.jsify()! as JSObject,
          );
          addTearDown(() => _remove(navigator, entry.key.toJS));
        }
        final c = DrawerController<void, void>(
          points: const [DrawerSnap.pixels(220)],
        );
        tester.pumpComponent(
          SdkDrawer<void, void>(
            id: 'ios-sheet',
            title: 'Search',
            trigger: 'Open',
            controller: c,
            driver: DrawerDriver.pointer,
            initialFocusSelector: '[data-drawer-start]',
            content: (_) => div([
              button(attributes: {'data-drawer-start': ''}, [.text('Start')]),
              input(id: 'field'),
              input(id: 'switch', type: InputType.checkbox),
              input(id: 'choice', type: InputType.radio),
            ]),
          ),
        );
        c.open();
        await pumpEventQueue();
        final field = web.document.getElementById('field') as web.HTMLElement;
        bool touch({bool cancelable = true}) {
          final e = web.Event(
            'touchend',
            web.EventInit(bubbles: true, cancelable: cancelable),
          );
          field.dispatchEvent(e);
          return e.defaultPrevented;
        }

        // A checkbox or a radio takes the click that follows its first tap.
        for (final id in ['switch', 'choice']) {
          final toggle = web.document.getElementById(id)!;
          final toggleTap = web.Event(
            'touchend',
            web.EventInit(bubbles: true, cancelable: true),
          );
          toggle.dispatchEvent(toggleTap);
          expect(toggleTap.defaultPrevented, isFalse, reason: id);
        }
        expect(touch(cancelable: false), isFalse);
        c.startDrag();
        expect(touch(), isFalse);
        c.endDrag(cancel: true);
        expect(touch(), intercept);
        expect(web.document.activeElement == field, intercept);
        expect(touch(), isFalse);
        c.close();
      },
    );
  }

  testClient(
    'sheet keyboard motion retargets from the drawn position and keeps running during a pan',
    (tester) async {
      final measure = overrideVisualViewport();
      final key = 'matchMedia'.toJS;
      final original = globalContext.getProperty<JSFunction>(key);
      addTearDown(() => globalContext.setProperty(key, original));
      var reduced = false;
      globalContext.setProperty(
        key,
        ((JSString query) => original.callAsFunction(
          globalContext,
          query.toDart == '(prefers-reduced-motion: reduce)'
              ? (reduced ? 'all' : 'not all').toJS
              : query,
        )).toJS,
      );
      final controller = DialogController<void, void>();
      tester.pumpComponent(
        SdkDialog<void, void>(
          id: 'moving-sheet',
          controller: controller,
          title: 'Details',
          presentation: PopupPresentation.sheet,
          keepMounted: true,
          dialogAttributes: const {'style': 'translate: 3px -7px'},
          content: (_) => input(),
        ),
      );
      controller.open();
      await pumpEventQueue();
      final panel =
          web.document.getElementById('moving-sheet') as web.HTMLElement;
      double top() => panel.getBoundingClientRect().top;
      final origin = top(), left = panel.getBoundingClientRect().left;
      Future<web.Animation> start(int covered, int offset) async {
        measure(covered, offset);
        await _frame();
        final animation = panel.getAnimations().toDart.single;
        animation.pause();
        animation.currentTime = 0.toJS;
        expect(
          (animation.effect!.getTiming().duration as JSNumber).toDartDouble,
          250,
        );
        return animation;
      }

      final opening = await start(120, 0);
      expect(top(), closeTo(origin, 1));
      expect(panel.getBoundingClientRect().left, closeTo(left, 1));
      opening.currentTime = 80.toJS;
      final midway = top();
      expect(midway, inExclusiveRange(origin - 120, origin));
      measure(120, 25);
      await _frame();
      expect(panel.getAnimations().toDart.single, opening);
      expect(top(), closeTo(midway + 25, 1));
      final from = top(), replacement = await start(180, 25);
      expect(opening.playState, 'idle');
      expect(top(), closeTo(from, 1));
      replacement.finish();
      expect(top(), closeTo(origin - 155, 1));
      final closing = await start(0, 0);
      expect(top(), closeTo(origin - 155, 1));
      closing.finish();
      expect(top(), closeTo(origin, 1));

      reduced = true;
      measure(90, 0);
      await _frame();
      expect(panel.getAnimations().toDart, isEmpty);
      expect(top(), closeTo(origin - 90, 1));
      reduced = false;
      final interrupted = await start(180, 0);
      controller.close();
      await pumpEventQueue();
      expect(interrupted.playState, 'idle');
    },
  );

  for (final drawer in [false, true]) {
    testClient(
      'focused fields stay visible inside a scrollable ${drawer ? "drawer" : "dialog sheet"}',
      (tester) async {
        final measure = overrideVisualViewport();
        web.HTMLElement el(String id) =>
            web.document.getElementById(id) as web.HTMLElement;
        final contents = div(
          id: 'field-list',
          attributes: {
            'style': 'height:clamp(50px,calc(100px + var(--visual-viewport-height,100vh) - 100vh),100px);overflow:auto',
          },
          [
            div(attributes: {'style': 'height:180px'}, []),
            input(id: 'field'),
            div(attributes: {'style': 'height:100px'}, []),
          ],
        );
        final dialog = DialogController<void, void>();
        final controller = DrawerController<void, void>(
          points: const [DrawerSnap.pixels(220)],
        );
        tester.pumpComponent(
          drawer
              ? SdkDrawer<void, void>(
                  id: 'sheet',
                  title: 'Fields',
                  trigger: 'Open',
                  controller: controller,
                  driver: DrawerDriver.pointer,
                  content: (_) => contents,
                )
              : SdkDialog<void, void>(
                  id: 'sheet',
                  title: 'Fields',
                  controller: dialog,
                  presentation: PopupPresentation.sheet,
                  content: (_) => contents,
                ),
        );
        if (drawer) {
          controller.open();
        } else {
          dialog.open();
        }
        await pumpEventQueue();
        final list = el('field-list'), field = el('field'), sheet = el('sheet');
        final outerScroll = sheet.scrollTop;
        Future<void> checkVisible() async {
          final deadline = DateTime.now().add(const Duration(seconds: 3));
          while (field.getBoundingClientRect().bottom + 15 >
                  list.getBoundingClientRect().bottom &&
              DateTime.now().isBefore(deadline)) {
            await Future<void>.delayed(const Duration(milliseconds: 16));
          }
          expect(
            list.scrollTop,
            greaterThan(0),
            reason: 'The focused field should scroll inside its list',
          );
          expect(
            field.getBoundingClientRect().bottom + 15,
            lessThanOrEqualTo(list.getBoundingClientRect().bottom),
          );
          expect(sheet.scrollTop, outerScroll);
        }

        final handle = sheet.querySelector(
          '[data-slot=drawer-handle],[data-slot=sheet-handle]',
        ) as web.HTMLElement?;
        handle?.focus(web.FocusOptions(preventScroll: true));
        if (drawer) controller.startDrag();
        field.focus(web.FocusOptions(preventScroll: true));
        if (!web.document.hasFocus()) {
          field.dispatchEvent(
            web.FocusEvent('focusin', web.FocusEventInit(bubbles: true)),
          );
        }
        if (drawer) {
          await Future<void>.delayed(const Duration(milliseconds: 80));
          expect(list.scrollTop, 0);
          controller.endDrag(cancel: true);
        }
        await checkVisible();
        final before = list.scrollTop;
        measure(100, 0);
        await pumpEventQueue();
        await checkVisible();
        expect(list.scrollTop, greaterThan(before));
      },
    );
  }

  for (final family in [
    'dialog',
    'popover',
    'menu',
    'select',
    'pointer drawer',
    'scroll drawer',
  ]) {
    testClient(
      'the $family sheet follows the visible bottom through keyboard resize and pan',
      (tester) async {
        final height = web.window.innerHeight;
        final measure = overrideVisualViewport();
        final dialog = DialogController<void, void>();
        final popover = PopoverController<void, void>();
        final menu = SdkMenuController(const [MenuEntry('one', 'One')]);
        final select = SelectController(const [SelectOption('one', 'One')]);
        final drawer = DrawerController<void, void>(
          points: const [DrawerSnap.fraction(.5)],
        );
        const sheet = PopupPresentation.sheet;
        final Component popup;
        final String selector;
        final void Function() open;
        switch (family) {
          case 'dialog':
            popup = SdkDialog<void, void>(
              id: 'panel',
              title: 'Dialog',
              controller: dialog,
              presentation: sheet,
              content: (_) => input(),
            );
            selector = '#panel';
            open = () => dialog.open();
          case 'popover':
            popup = SdkPopover<void, void>(
              id: 'panel',
              label: 'Popover',
              trigger: 'Open',
              controller: popover,
              presentation: sheet,
              content: (_) => input(),
            );
            selector = '#panel';
            open = () => popover.open();
          case 'menu':
            popup = SdkMenu(
              id: 'menu',
              label: 'Menu',
              controller: menu,
              presentation: sheet,
            );
            selector = '[data-slot=menu-content]';
            open = () => menu.setOpen(true);
          case 'select':
            popup = SdkSelect(
              id: 'select',
              label: 'Select',
              placeholder: 'Pick',
              controller: select,
              presentation: sheet,
            );
            selector = '[data-slot=choice-popup]';
            open = () => select.open();
          default:
            popup = SdkDrawer<void, void>(
              id: 'panel',
              title: 'Drawer',
              trigger: 'Open',
              controller: drawer,
              driver: family == 'pointer drawer'
                  ? DrawerDriver.pointer
                  : DrawerDriver.scrollSnap,
              content: (_) => input(),
            );
            selector = '#panel';
            open = () => drawer.open();
        }
        tester.pumpComponent(popup);
        await pumpEventQueue();
        open();
        await pumpEventQueue();
        final panel = web.document.querySelector(selector) as web.HTMLElement;
        final original = panel.getBoundingClientRect().bottom;
        final surface =
            panel.querySelector('[data-slot=drawer-surface]') ?? panel;
        final css = web.window.getComputedStyle(surface);
        int available(String axis) => int.parse(
          css.getPropertyValue('--available-$axis').replaceAll('px', '').trim(),
        );
        expect(available('height'), height);
        expect(available('width'), web.document.documentElement!.clientWidth);
        expect(panel.style.getPropertyValue('--keyboard-inset'), '0px');
        measure(120, 15);
        await _frame();
        for (final motion
            in panel
                .getAnimations(web.GetAnimationsOptions(subtree: true))
                .toDart) {
          motion.finish();
        }
        await pumpEventQueue();
        expect(available('height'), height - 105);
        expect(panel.style.getPropertyValue('--keyboard-inset'), '105px');
        expect(panel.hasAttribute('data-keyboard'), isTrue);
        expect(
          panel.getBoundingClientRect().bottom,
          closeTo(original - 105, 1),
        );
        if (family.endsWith('drawer')) {
          expect(drawer.extent, closeTo((height - 105) / 2, 1));
        }
        measure(120, 55);
        await pumpEventQueue();
        expect(available('height'), height - 65);
        expect(panel.getBoundingClientRect().bottom, closeTo(original - 65, 1));
        measure(120, 0, scale: 2);
        await pumpEventQueue();
        expect(available('height'), height);
        expect(panel.hasAttribute('data-keyboard'), isFalse);
        expect(panel.getBoundingClientRect().bottom, closeTo(original, 1));
      },
    );
  }
}
