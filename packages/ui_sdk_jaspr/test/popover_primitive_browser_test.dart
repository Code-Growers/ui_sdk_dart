@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

Component _trigger(PopoverParts parts, String id, String text) {
  final props = PopoverTriggerProps(id);
  final view = parts.trigger.resolve(props);
  return SdkDomPart(
    slot: 'trigger',
    tag: 'button',
    id: id,
    attributes: {
      'type': 'button',
      'aria-expanded': '${view.open}',
      'aria-controls': view.controls,
    },
    events: {
      'click': (_) => parts.trigger.resolve(props).press(),
      'pointerenter': (_) => parts.trigger.resolve(props).enter(),
      'pointerleave': (_) => parts.trigger.resolve(props).leave(),
    },
    children: [Component.text(text)],
  );
}

void main() {
  testClient(
    'an authored popover anchors to its trigger, names itself and closes',
    (tester) async {
      tester.pumpComponent(
        SdkPrimitive(
          definition: popoverPrimitive,
          options: const SdkPopoverOptions.declarative(id: 'menu'),
          builder: (instance) {
            final parts = instance.parts;
            return div([
              _trigger(parts, 'pick', 'Pick'),
              SdkPopoverPart(
                children: [
                  // A registered title part names the content.
                  SdkPrimitivePart(
                    slot: 'title',
                    builder: (_) => h2(id: parts.title.resolve(null).id, [
                      Component.text('Options'),
                    ]),
                  ),
                  SdkDomPart(
                    slot: 'close',
                    tag: 'button',
                    id: 'close',
                    attributes: const {'type': 'button'},
                    events: {'click': (_) => parts.close.resolve(null).press()},
                    children: [Component.text('Close')],
                  ),
                ],
              ),
            ]);
          },
        ),
      );
      await pumpEventQueue();
      web.HTMLElement el(String id) =>
          web.document.getElementById(id) as web.HTMLElement;
      final panel = el('menu');
      expect(el('pick').getAttribute('data-popover-owner'), 'menu');
      expect(panel.matches(':popover-open'), isFalse);

      el('pick').focus();
      el('pick').click();
      await pumpEventQueue();
      expect(panel.matches(':popover-open'), isTrue);
      expect(el('pick').getAttribute('aria-expanded'), 'true');
      expect(panel.getAttribute('role'), 'dialog');
      expect(panel.getAttribute('aria-labelledby'), 'menu-title');
      final trigger = el('pick').getBoundingClientRect();
      final box = panel.getBoundingClientRect();
      expect(
        box.top,
        greaterThanOrEqualTo(trigger.bottom),
        reason: 'Below it.',
      );

      el('close').click();
      await pumpEventQueue();
      expect(panel.matches(':popover-open'), isFalse);
      expect(web.document.activeElement, el('pick'));
    },
  );

  testClient('an authored tooltip opens on hover and describes its trigger', (
    tester,
  ) async {
    tester.pumpComponent(
      SdkPrimitive(
        definition: tooltipPrimitive,
        options: const SdkPopoverOptions.declarative(
          id: 'tip',
          delay: Duration.zero,
        ),
        builder: (instance) => div([
          _trigger(instance.parts, 'save', 'Save'),
          SdkPopoverPart(children: [Component.text('Save the file')]),
        ]),
      ),
    );
    await pumpEventQueue();
    final panel = web.document.getElementById('tip') as web.HTMLElement;
    final save = web.document.getElementById('save') as web.HTMLElement;
    save.dispatchEvent(web.PointerEvent('pointerenter'));
    await pumpEventQueue();
    expect(panel.matches(':popover-open'), isTrue);
    expect(panel.getAttribute('role'), 'tooltip');
    expect(panel.textContent, contains('Save the file'));
    save.click();
    await pumpEventQueue();
    expect(panel.matches(':popover-open'), isFalse);
  });

  testClient('an authored hover card opens on hover and ignores presses', (
    tester,
  ) async {
    tester.pumpComponent(
      SdkPrimitive(
        definition: hoverCardPrimitive,
        options: const SdkPopoverOptions.declarative(
          id: 'card',
          delay: Duration.zero,
        ),
        builder: (instance) => div([
          _trigger(instance.parts, 'profile', 'Profile'),
          SdkPopoverPart(children: [Component.text('Profile card')]),
        ]),
      ),
    );
    await pumpEventQueue();
    final panel = web.document.getElementById('card') as web.HTMLElement;
    final link = web.document.getElementById('profile') as web.HTMLElement;
    link.click();
    await pumpEventQueue();
    expect(panel.matches(':popover-open'), isFalse);
    link.dispatchEvent(web.PointerEvent('pointerenter'));
    await pumpEventQueue();
    expect(panel.matches(':popover-open'), isTrue);
    expect(panel.getAttribute('data-slot'), 'hover-card-content');
  });
}
