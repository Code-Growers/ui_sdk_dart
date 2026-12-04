@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

Future<void> _until(bool Function() done) async {
  for (var i = 0; i < 100 && !done(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

void main() {
  testClient('authored resizable panels lay out and resize by key', (
    tester,
  ) async {
    tester.pumpComponent(
      div(
        attributes: const {'style': 'width:410px'},
        [
          SdkPrimitive(
            definition: resizablePrimitive,
            options: const SdkResizableOptions.declarative(),
            builder: (instance) {
              final parts = instance.parts;
              Component panel(ResizablePanelProps props) {
                final view = parts.panel.resolve(props);
                return SdkPrimitivePart(
                  slot: 'panel',
                  properties: {
                    'id': props.id,
                    if (props.defaultSize case final size?) 'defaultSize': size,
                  },
                  builder: (_) => div(
                    id: props.id,
                    attributes: {
                      'style': view.size == null
                          ? 'flex:1 1 0px'
                          : 'flex:${view.size} 1 0px;min-width:0',
                    },
                    [Component.text(props.id)],
                  ),
                );
              }

              final handle = parts.handle.resolve(0);
              return SdkDomPart(
                slot: 'root',
                tag: 'div',
                attributes: const {'style': 'display:flex'},
                children: [
                  panel(
                    const ResizablePanelProps(
                      'nav',
                      defaultSize: PanelSize(25),
                    ),
                  ),
                  SdkDomPart(
                    slot: 'handle',
                    tag: 'div',
                    id: 'handle',
                    attributes: {
                      'role': 'separator',
                      'tabindex': '0',
                      'aria-valuenow': '${handle.value.round()}',
                      'style': 'flex:0 0 10px',
                    },
                    events: {
                      'keydown': (event) {
                        final e = event as web.KeyboardEvent;
                        if (parts.handle.resolve(0).key(e.key)) {
                          e.preventDefault();
                        }
                      },
                      'keyup': (_) => parts.handle.resolve(0).end(),
                    },
                  ),
                  panel(const ResizablePanelProps('main')),
                ],
              );
            },
          ),
        ],
      ),
    );
    final nav = web.document.getElementById('nav') as web.HTMLElement;
    final handle = web.document.getElementById('handle') as web.HTMLElement;
    await _until(() => handle.getAttribute('aria-valuenow') == '25');
    expect(handle.getAttribute('aria-valuenow'), '25');
    await _until(() => nav.getBoundingClientRect().width.round() == 100);
    expect(nav.getBoundingClientRect().width.round(), 100);

    handle.dispatchEvent(
      web.KeyboardEvent(
        'keydown',
        web.KeyboardEventInit(key: 'ArrowRight', cancelable: true),
      ),
    );
    handle.dispatchEvent(
      web.KeyboardEvent('keyup', web.KeyboardEventInit(key: 'ArrowRight')),
    );
    await pumpEventQueue();
    expect(handle.getAttribute('aria-valuenow'), '26');
    await _until(() => nav.getBoundingClientRect().width.round() == 104);
    expect(nav.getBoundingClientRect().width.round(), 104);
  });
}
