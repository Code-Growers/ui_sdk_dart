@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient('an authored tree roves focus, expands and selects', (
    tester,
  ) async {
    tester.pumpComponent(
      SdkPrimitive(
        definition: treePrimitive,
        options: SdkTreeOptions.declarative(
          id: 'files',
          items: treeFromPaths(['src/a.dart', 'README.md']),
        ),
        builder: (instance) {
          final parts = instance.parts;
          Component item(TreeItem node) {
            final view = parts.item.resolve(node.value);
            return li(
              key: ValueKey(node.value),
              id: view.id,
              attributes: {
                'role': 'treeitem',
                'aria-level': '${view.level}',
                'aria-labelledby': view.labelId,
                if (view.expanded != null) 'aria-expanded': '${view.expanded}',
                if (view.selected != null) 'aria-selected': '${view.selected}',
                'tabindex': view.tabbable ? '0' : '-1',
              },
              events: {
                'focus': (_) => parts.item.resolve(node.value).focused(),
                'click': (e) {
                  e.stopPropagation();
                  parts.item.resolve(node.value).press();
                },
                'keydown': (event) {
                  final e = event as web.KeyboardEvent;
                  if (e.target != e.currentTarget) return;
                  if (parts.root.resolve(null).key(e.key)) e.preventDefault();
                },
              },
              [
                span(id: view.labelId, [Component.text(node.label)]),
                if (view.expanded == true)
                  ul(
                    id: view.groupId,
                    attributes: const {'role': 'group'},
                    [for (final child in node.children!) item(child)],
                  ),
              ],
            );
          }

          return ul(
            attributes: const {'role': 'tree'},
            [for (final node in parts.root.resolve(null).items) item(node)],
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
    expect(el('files-src').getAttribute('tabindex'), '0');
    el('files-src').focus();
    press('ArrowRight');
    await pumpEventQueue();
    expect(el('files-src').getAttribute('aria-expanded'), 'true');
    press('ArrowDown');
    await pumpEventQueue();
    final child = el('files-${Uri.encodeComponent('src/a.dart')}');
    expect(web.document.activeElement, child);
    expect(child.getAttribute('aria-level'), '2');
    el('files-README.md').click();
    await pumpEventQueue();
    expect(el('files-README.md').getAttribute('aria-selected'), 'true');
  });
}
