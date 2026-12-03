@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  for (final nested in [false, true]) {
    testClient(
      'arrows follow the scroll extent, hover and close (list scroller=$nested)',
      (tester) async {
        final rows = [
          for (var i = 0; i < 80; i++) SelectOption('$i', 'Item $i'),
        ];
        final c = SelectController(rows);
        final style =
            web.document.createElement('style') as web.HTMLStyleElement;
        style.textContent = nested
            ? '#s-list {max-height:120px;overflow:auto}'
            : '[data-slot=choice-popup] {max-height:120px!important}';
        web.document.head!.append(style);
        addTearDown(() => style.remove());
        tester.pumpComponent(
          SdkSelect(
            id: 's',
            label: 'Item',
            placeholder: 'Choose',
            controller: c,
            keepMounted: true,
            optionBuilder: (o, _, _) =>
                div(attributes: {'style': 'height:24px'}, [.text(o.label)]),
            scrollUpArrow: span([.text('Up')]),
            scrollDownArrow: span([.text('Down')]),
          ),
        );
        await pumpEventQueue();
        (web.document.getElementById('s-trigger') as web.HTMLButtonElement)
            .click();
        await pumpEventQueue();
        final panel = web.document.querySelector(
          '[data-slot=choice-popup]',
        ) as web.HTMLElement;
        final scroller = nested
            ? web.document.getElementById('s-list') as web.HTMLElement
            : panel;
        final up = panel.querySelector('[data-slot=scroll-up-arrow]')!,
            down = panel.querySelector('[data-slot=scroll-down-arrow]')!;
        Future<void> until(bool Function() check) async {
          for (var i = 0; !check() && i < 100; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 15));
          }
          expect(check(), true);
        }

        void pointer(web.Element target, String event, String kind) =>
            target.dispatchEvent(
              web.PointerEvent(event, web.PointerEventInit(pointerType: kind)),
            );
        await until(() => !down.hasAttribute('hidden'));
        expect(up.hasAttribute('hidden'), true);
        expect(down.getAttribute('aria-hidden'), 'true');
        void expectHit(web.Element arrow) {
          final rect = arrow.getBoundingClientRect();
          expect(
            arrow.contains(
              web.document.elementFromPoint(
                rect.left + rect.width / 2,
                rect.top + rect.height / 2,
              ),
            ),
            true,
          );
        }

        expectHit(down);
        pointer(down, 'pointerenter', 'touch');
        await Future<void>.delayed(const Duration(milliseconds: 80));
        expect(scroller.scrollTop, 0);
        pointer(down, 'pointerenter', 'mouse');
        await until(
          () => scroller.scrollTop > 10 && !up.hasAttribute('hidden'),
        );
        pointer(down, 'pointerleave', 'mouse');
        final paused = scroller.scrollTop;
        await Future<void>.delayed(const Duration(milliseconds: 80));
        expect(scroller.scrollTop, paused);
        scroller.scrollTop = scroller.scrollHeight.toDouble();
        await until(() => down.hasAttribute('hidden'));
        expectHit(up);
        pointer(up, 'pointerenter', 'pen');
        await until(() => !down.hasAttribute('hidden'));
        c.dismiss();
        await until(
          () => up.hasAttribute('hidden') && down.hasAttribute('hidden'),
        );
        c.replaceOptions(rows.take(1));
        c.open();
        await pumpEventQueue();
        expect(up.hasAttribute('hidden'), true);
        expect(down.hasAttribute('hidden'), true);
        c.replaceOptions(rows);
        await until(() => !down.hasAttribute('hidden'));
        expect(c.selectedValues, isEmpty);
      },
    );
  }
}
