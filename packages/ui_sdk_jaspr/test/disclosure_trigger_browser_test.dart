@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  for (final accordion in [false, true]) {
    testClient(
      'custom disclosure trigger semantics and keys (accordion=$accordion)',
      (tester) async {
        final requests = <Object>[];
        final sections = AccordionController([
          'item',
        ], onChange: (event) => requests.add(event.reason));
        final collapse = CollapsibleController();
        final original = web.window.location.href;
        addTearDown(() => web.window.history.replaceState(null, '', original));
        String tag = 'div';
        Map<String, String> attrs = {};
        bool disabled = false;
        late void Function(void Function()) update;
        tester.pumpComponent(
          StatefulBuilder(
            builder: (_, setState) {
              update = setState;
              final child = span(id: 'trigger-child', [.text('Show details')]);
              return accordion
                  ? SdkAccordion(
                      id: 'group',
                      controller: sections,
                      triggerTag: (_) => tag,
                      triggerAttributes: (_) => attrs,
                      triggerDisabled: (_) => disabled,
                      triggerBuilder: (_, _) => child,
                      panelBuilder: (_) => .text('Contents'),
                    )
                  : SdkCollapsible(
                      id: 'panel',
                      controller: collapse,
                      triggerTag: tag,
                      triggerAttributes: attrs,
                      disabled: disabled,
                      trigger: child,
                      content: .text('Contents'),
                      onChange: (event) => requests.add(event.reason),
                    );
            },
          ),
        );
        await pumpEventQueue();
        Future<web.HTMLElement> render(
          String nextTag,
          Map<String, String> nextAttrs, {
          bool disable = false,
        }) async {
          update(() {
            tag = nextTag;
            attrs = nextAttrs;
            disabled = disable;
          });
          await pumpEventQueue();
          return web.document.querySelector('[aria-expanded]')
              as web.HTMLElement;
        }

        bool key(web.Element target, String value, [String type = 'keydown']) =>
            target.dispatchEvent(
              web.KeyboardEvent(
                type,
                web.KeyboardEventInit(
                  key: value,
                  bubbles: true,
                  cancelable: true,
                ),
              ),
            );

        var trigger = await render('div', {});
        expect(trigger.tagName, 'DIV');
        expect(trigger.getAttribute('tabindex'), '0');
        expect(trigger.getAttribute('role'), 'button');
        expect(
          key(web.document.getElementById('trigger-child')!, 'Enter'),
          isTrue,
        );
        expect(key(trigger, 'Escape'), isTrue);
        expect(requests, isEmpty);
        expect(key(trigger, 'Enter'), isFalse);
        expect(web.document.activeElement, trigger);
        expect(key(trigger, 'Enter', 'keyup'), isTrue);
        expect(requests, hasLength(1));
        await pumpEventQueue();
        expect(trigger.getAttribute('aria-expanded'), 'true');
        expect(key(trigger, ' '), isFalse);
        expect(key(trigger, ' ', 'keyup'), isTrue);
        expect(requests, hasLength(2));

        trigger = await render('div', {'role': 'switch', 'tabindex': '-1'});
        expect(trigger.getAttribute('role'), 'switch');
        expect(trigger.getAttribute('tabindex'), '-1');
        trigger = await render('a', {'href': '#details'});
        expect(trigger.tagName, 'A');
        expect(trigger.getAttribute('role'), 'button');
        expect(trigger.hasAttribute('tabindex'), isFalse);
        expect(
          key(trigger, 'Enter'),
          isTrue,
        ); // The browser activates the link.
        expect(key(trigger, ' '), isFalse);
        expect(requests, hasLength(3));
        trigger = await render('a', {'href': '#details', 'role': 'link'});
        expect(key(trigger, ' '), isTrue);
        expect(requests, hasLength(3));
        trigger = await render('a', {'href': '#blocked'}, disable: true);
        expect(trigger.getAttribute('aria-disabled'), 'true');
        expect(
          trigger.dispatchEvent(
            web.MouseEvent('click', web.MouseEventInit(cancelable: true)),
          ),
          isFalse,
        );
        expect(key(trigger, ' '), isFalse);
        expect(requests, hasLength(3));
        expect(web.window.location.hash, isNot('#blocked'));
        trigger = await render('button', {});
        expect(trigger.getAttribute('type'), 'button');
        expect(trigger.hasAttribute('role'), isFalse);
        expect(key(trigger, 'Enter'), isTrue);
        expect(key(trigger, ' '), isTrue);
        expect(requests, hasLength(3));
      },
    );
  }
}
