@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient('an authored waterfall roves focus and places bars', (
    tester,
  ) async {
    final spans = [
      WaterfallSpan(
        'req',
        'Request',
        0,
        100,
        children: [WaterfallSpan('db', 'Query', 10, 40)],
      ),
      WaterfallSpan('log', 'Log', 100, 100),
    ];
    tester.pumpComponent(
      SdkPrimitive(
        definition: waterfallPrimitive,
        options: SdkWaterfallOptions.declarative(id: 'trace', items: spans),
        builder: (instance) {
          final parts = instance.parts;
          final root = parts.root.resolve(null);
          return div(
            attributes: {'role': 'treegrid', 'aria-label': root.label},
            events: {
              'keydown': (event) {
                final e = event as web.KeyboardEvent;
                if (parts.root.resolve(null).key(e.key)) e.preventDefault();
              },
            },
            [
              for (final row in root.rows)
                () {
                  final v = row.span.value;
                  final view = parts.row.resolve(v);
                  final header = parts.rowHeader.resolve(v);
                  final bar = parts.bar.resolve(v);
                  return div(
                    key: ValueKey(v),
                    id: view.id,
                    attributes: {
                      'role': 'row',
                      'aria-level': '${view.level}',
                      if (view.expanded != null)
                        'aria-expanded': '${view.expanded}',
                      'tabindex': view.tabbable ? '0' : '-1',
                    },
                    events: {'focus': (_) => view.focused()},
                    [
                      div(
                        id: header.id,
                        attributes: {
                          'role': 'rowheader',
                          'tabindex': header.tabbable ? '0' : '-1',
                        },
                        events: {'focus': (_) => header.focused()},
                        [Component.text(row.span.label)],
                      ),
                      div(
                        id: bar.id,
                        attributes: {
                          'role': 'gridcell',
                          'aria-label': bar.label,
                          'tabindex': bar.tabbable ? '0' : '-1',
                          'style': 'margin-left:${bar.start}%',
                        },
                        events: {'focus': (_) => bar.focused()},
                        [],
                      ),
                    ],
                  );
                }(),
            ],
          );
        },
      ),
    );
    await pumpEventQueue();
    web.HTMLElement el(String id) =>
        web.document.getElementById(id) as web.HTMLElement;
    void press(String key) => web.document.activeElement!.dispatchEvent(
      web.KeyboardEvent(
        'keydown',
        web.KeyboardEventInit(key: key, bubbles: true, cancelable: true),
      ),
    );
    expect(el('trace-req-0').getAttribute('tabindex'), '0');
    expect(el('trace-log-2').style.marginLeft, '50%');

    el('trace-req-0').focus();
    press('ArrowRight');
    await pumpEventQueue();
    expect(el('trace-req-0').getAttribute('aria-expanded'), 'true');
    press('ArrowDown');
    await pumpEventQueue();
    expect(web.document.activeElement, el('trace-db-0'));
    press('ArrowRight');
    await pumpEventQueue();
    expect(web.document.activeElement, el('trace-db-1'));
    expect(el('trace-db-1').getAttribute('tabindex'), '0');
    expect(el('trace-db-0').getAttribute('tabindex'), '-1');
  });
}
