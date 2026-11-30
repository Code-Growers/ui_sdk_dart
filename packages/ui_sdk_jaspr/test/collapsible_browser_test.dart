@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;
import 'package:universal_web/js_interop.dart';

void main() {
  testClient(
    'closing CSS animation retains the panel until completion, including after reopening',
    (tester) async {
      final c = CollapsibleController();
      final complete = <bool>[];
      final css = web.HTMLStyleElement()
        ..textContent =
            '@keyframes panel-test-exit { from {opacity:1} to {opacity:0} } #motion[data-ending-style]{animation:panel-test-exit 30s linear}';
      web.document.head!.append(css);
      addTearDown(() => css.remove());
      tester.pumpComponent(
        SdkCollapsible(
          id: 'motion',
          defaultOpen: true,
          keepMounted: false,
          controller: c,
          onOpenChangeComplete: complete.add,
          trigger: .text('Details'),
          content: .text('Body'),
        ),
      );
      await pumpEventQueue();
      c.close();
      await pumpEventQueue();
      final panel = web.document.getElementById('motion') as web.HTMLElement;
      expect(panel.hasAttribute('inert'), true);
      expect(panel.getAnimations().toDart, isNotEmpty);
      c.open();
      await pumpEventQueue();
      expect(complete, [true]);
      expect(
        panel.style.getPropertyValue('--collapsible-panel-height'),
        isNotEmpty,
      );
      c.close();
      await pumpEventQueue();
      for (final animation in panel.getAnimations().toDart) {
        animation.finish();
      }
      await pumpEventQueue();
      expect(complete, [true, false]);
      expect(web.document.getElementById('motion'), isNull);
    },
  );
  testClient('find-in-page and imperative calls reveal a disabled disclosure', (
    tester,
  ) async {
    final c = CollapsibleController();
    final causes = <DisclosureReason>[];
    tester.pumpComponent(
      SdkCollapsible(
        id: 'panel',
        controller: c,
        disabled: true,
        hiddenUntilFound: true,
        onChange: (e) => causes.add(e.reason),
        trigger: .text('Reveal'),
        content: span([.text('Needle')]),
      ),
    );
    await pumpEventQueue();
    final panel = web.document.getElementById('panel')!;
    final trigger =
        web.document.querySelector('[aria-controls="panel"]')
            as web.HTMLButtonElement;
    expect(panel.getAttribute('hidden'), 'until-found');
    trigger.click();
    expect(c.isOpen, false);
    panel.dispatchEvent(web.Event('beforematch'));
    await pumpEventQueue();
    expect(panel.hasAttribute('hidden'), false);
    c.close();
    c.focus();
    await pumpEventQueue();
    expect(web.document.activeElement, trigger);
    expect(trigger.getAttribute('aria-expanded'), 'false');
    expect(causes, [DisclosureReason.findInPage, DisclosureReason.imperative]);
  });
}
