@TestOn('browser')
library;

// Jaspr's HTML elements are lowercase classes (label, form, option, a, b,
// i, p, s...), so short parameter names here shadow them on purpose.
// ignore_for_file: avoid_types_as_parameter_names

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

import 'viewport_fixture.dart';

void main() {
  testClient(
    'placed toasts follow the visible bottom while top and inline regions keep their positions',
    (tester) async {
      final measure = overrideVisualViewport();
      final queue = Toaster()..show('Saved', persistent: true);
      tester.pumpComponent(
        div([
          SdkToastRegion(
            id: 'top',
            toaster: queue,
            side: ToastSide.top,
            placed: true,
          ),
          SdkToastRegion(id: 'bottom', toaster: queue, placed: true),
          SdkToastRegion(id: 'inline', toaster: queue),
        ]),
      );
      await pumpEventQueue();
      web.HTMLElement region(String id) =>
          web.document.getElementById(id) as web.HTMLElement;
      final bottom = region('bottom'),
          top = region('top'),
          inline = region('inline');
      final initial = bottom.getBoundingClientRect().bottom,
          upper = top.getBoundingClientRect().top,
          flow = inline.getBoundingClientRect().top;
      for (final (height, offset, scale, inset) in [
        (180, 0, 1.0, 180),
        (180, 40, 1.0, 140),
        (180, 40, 2.0, 0),
        (0, 0, 1.0, 0),
      ]) {
        measure(height, offset, scale: scale);
        await pumpEventQueue();
        expect(
          bottom.getBoundingClientRect().bottom,
          closeTo(initial - inset, 1),
        );
        expect(top.getBoundingClientRect().top, upper);
        expect(inline.getBoundingClientRect().top, flow);
        for (final element in [bottom, top, inline]) {
          expect(element.hasAttribute('data-keyboard'), inset > 0);
          expect(
            element.style.getPropertyValue('--keyboard-inset'),
            '${inset}px',
          );
          expect(element.style.getPropertyValue('--toast-count'), '1');
        }
      }
    },
  );

  testClient(
    'a placed toast can receive focus over a modal and Escape does not dismiss the dialog',
    (tester) async {
      final dialog = DialogController<void, void>(), queue = Toaster();
      tester.pumpComponent(
        div([
          SdkDialog(
            id: 'blocking',
            title: 'Details',
            controller: dialog,
            content: (_) => .text('Panel'),
          ),
          SdkToastRegion(id: 'persistent-toasts', toaster: queue, placed: true),
        ]),
      );
      dialog.open();
      await pumpEventQueue();
      final panel = web.document.getElementById('blocking') as web.HTMLElement;
      expect(panel.matches(':modal'), true);
      final id = queue.show('Saved', persistent: true);
      await pumpEventQueue();
      final root = web.document.getElementById('persistent-toasts')!;
      expect(root.matches(':popover-open'), true);
      expect(panel.matches(':popover-open'), true);
      final toast = web.document.getElementById(
        'persistent-toasts-$id',
      ) as web.HTMLElement;
      toast.focus();
      expect(web.document.activeElement, toast);
      toast.dispatchEvent(
        web.PointerEvent(
          'pointerdown',
          web.PointerEventInit(bubbles: true, button: 1),
        ),
      );
      expect(dialog.isOpen, true);
      toast.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: 'Escape', bubbles: true, cancelable: true),
        ),
      );
      await pumpEventQueue();
      expect(dialog.isOpen, true);
      expect(panel.matches(':modal'), true);
      dialog.close();
    },
  );

  testClient('focus goes to the next toast, else the one before, else back', (
    tester,
  ) async {
    final q = Toaster();
    for (final text in ['One', 'Two', 'Three']) {
      q.show(text, persistent: true);
    }
    tester.pumpComponent(SdkToastRegion(id: 'focus-toasts', toaster: q));
    await pumpEventQueue();
    List<web.HTMLElement> toasts() {
      final list = web.document.querySelectorAll(
        '#focus-toasts [data-toast]:not([data-leaving])',
      );
      return [
        for (var i = 0; i < list.length; i++) list.item(i)! as web.HTMLElement,
      ];
    }

    String idOf(web.HTMLElement el) => el.getAttribute('data-toast')!;
    final order = toasts();
    expect(order, hasLength(3));
    order[1].focus();
    q.dismiss(idOf(order[1]));
    await pumpEventQueue();
    expect(web.document.activeElement, order[2]);
    q.dismiss(idOf(order[2]));
    await pumpEventQueue();
    expect(web.document.activeElement, order[0]);
  });

  testClient(
    'stack measurement and inert exit follow CSS animation completion',
    (tester) async {
      final q = Toaster(), first = q.show('Older', persistent: true);
      q.show('Newer', persistent: true);
      tester.pumpComponent(
        div([
          Component.element(
            tag: 'style',
            children: [
              Component.text(
                '@keyframes toast-out {from{opacity:1}to{opacity:0}} [data-toast]{height:30px} [data-leaving]{animation:toast-out 1s}',
              ),
            ],
          ),
          SdkToastRegion(id: 'alerts', toaster: q),
        ]),
      );
      await pumpEventQueue();
      final root = web.document.getElementById('alerts') as web.HTMLElement;
      final older =
          web.document.getElementById('alerts-$first') as web.HTMLElement;
      expect(root.style.getPropertyValue('--toast-count'), '2');
      expect(older.style.getPropertyValue('--toast-offset'), '30px');
      q.dismiss(first);
      await pumpEventQueue();
      expect(older.isConnected, true);
      expect(older.hasAttribute('inert'), true);
      expect(root.style.getPropertyValue('--toast-count'), '1');
      older.getAnimations().toDart.single.finish();
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(older.isConnected, false);
    },
  );

  // Port of the upstream toast spec "a closing toast doesn't wait for a paused
  // animation inside it".
  testClient("a closing toast doesn't wait for a paused animation inside it", (
    tester,
  ) async {
    final style = web.HTMLStyleElement()
      ..textContent =
          '@keyframes countdown { to { opacity: 0.5 } } '
          '#paused-toasts [data-slot=toast-root] > * '
          '{ animation: countdown 20s linear paused }';
    web.document.head!.append(style);
    addTearDown(() => style.remove());
    final queue = Toaster();
    tester.pumpComponent(SdkToastRegion(id: 'paused-toasts', toaster: queue));
    queue.show('Saved', persistent: true);
    await pumpEventQueue();
    final root = web.document.querySelector(
      '#paused-toasts [data-slot=toast-root]',
    )!;
    expect(
      root
          .getAnimations(web.GetAnimationsOptions(subtree: true))
          .toDart
          .any((a) => a.playState == 'paused'),
      isTrue,
    );
    queue.dismissAll();
    for (var i = 0; root.isConnected && i < 50; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    expect(root.isConnected, isFalse);
  });

  // Ports of the upstream toast-attention.test.ts cases for a shared shortcut.
  for (final newest in ['first', 'second']) {
    testClient(
      'a shortcut two regions share moves focus to the newest toast, in the $newest region',
      (tester) async {
        final toasters = {'first': Toaster(), 'second': Toaster()};
        tester.pumpComponent(
          div([
            button(id: 'opener', [.text('Open')]),
            for (final entry in toasters.entries)
              SdkToastRegion(id: entry.key, toaster: entry.value),
          ]),
        );
        final other = newest == 'first' ? 'second' : 'first';
        toasters[other]!.show('Saved', id: 'old', persistent: true);
        toasters[newest]!.show('Deleted', id: 'new', persistent: true);
        await pumpEventQueue();
        final opener = web.document.getElementById('opener') as web.HTMLElement;
        opener.focus();
        void f6() => web.document.activeElement!.dispatchEvent(
          web.KeyboardEvent(
            'keydown',
            web.KeyboardEventInit(key: 'F6', bubbles: true, cancelable: true),
          ),
        );
        f6();
        expect(web.document.activeElement?.id, '$newest-new');
        f6();
        expect(web.document.activeElement, opener);
        toasters[newest]!.dismissAll();
        await pumpEventQueue();
        opener.focus();
        f6();
        expect(web.document.activeElement?.id, '$other-old');
        // Focus stays the region's own, also with a newer toast elsewhere.
        toasters[newest]!.show('Again', persistent: true);
        await pumpEventQueue();
        f6();
        expect(web.document.activeElement, opener);
      },
    );
  }

  // angular toast.test.ts
  testClient('a description that an update brings describes the toast', (
    tester,
  ) async {
    final queue = Toaster();
    final id = queue.show('Uploading', persistent: true);
    tester.pumpComponent(SdkToastRegion(id: 'late', toaster: queue));
    await pumpEventQueue();
    final toast = web.document.querySelector('[data-slot="toast-root"]')!;
    String? described() => toast.getAttribute('aria-describedby');
    expect(described(), isNull);
    queue.update(id, title: 'Uploaded', description: 'report.pdf, 2 MB');
    await pumpEventQueue();
    expect(
      web.document.getElementById(described()!)!.textContent,
      'report.pdf, 2 MB',
    );
    expect(
      web.document
          .getElementById(toast.getAttribute('aria-labelledby')!)!
          .textContent,
      'Uploaded',
    );
  });
}
