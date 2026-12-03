@TestOn('browser')
library;

import 'dart:async';

import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient('kept tree groups follow expansion under a display utility', (
    tester,
  ) async {
    final css = web.HTMLStyleElement()
      ..textContent = '[role=group] { display:grid }';
    web.document.head!.append(css);
    addTearDown(() => css.remove());
    final c = TreeController(treeFromPaths(['src/widget']));
    tester.pumpComponent(
      SdkTree(
        id: 'kept-tree',
        label: 'Files',
        controller: c,
        keepMounted: true,
      ),
    );
    await pumpEventQueue();
    final group = web.document.querySelector('[data-slot=tree-group]')!;
    expect(web.window.getComputedStyle(group).display, 'none');
    c.toggleBranch('src');
    await pumpEventQueue();
    expect(web.window.getComputedStyle(group).display, 'grid');
    c.toggleBranch('src');
    await pumpEventQueue();
    expect(web.window.getComputedStyle(group).display, 'none');
  });

  testClient('a current page reveals its ancestors when tree data arrives', (
    tester,
  ) async {
    final controller = TreeController([], current: 'page');
    tester.pumpComponent(
      SdkTree(id: 'docs', label: 'Docs', controller: controller),
    );
    await pumpEventQueue();
    final items = [
      TreeItem(
        'root',
        'Root',
        children: [
          TreeItem('folder', 'Folder', children: [TreeItem('page', 'Page')]),
        ],
      ),
    ];
    controller.replaceItems(items);
    await pumpEventQueue();
    for (final id in ['docs-root', 'docs-folder']) {
      expect(
        web.document.getElementById(id)?.getAttribute('aria-expanded'),
        'true',
      );
    }
    expect(
      web.document.getElementById('docs-page')?.getAttribute('aria-current'),
      'page',
    );
    controller.toggleBranch('folder');
    controller.replaceItems(items);
    await pumpEventQueue();
    expect(controller.isExpanded('folder'), isFalse);
  });

  testClient('virtual rows retain hierarchy and End focuses the last leaf', (
    tester,
  ) async {
    final c = TreeController(
      [
        TreeItem(
          'src',
          'Source',
          children: [for (var i = 0; i < 150; i++) TreeItem('f$i', 'File $i')],
        ),
      ],
      expanded: ['src'],
    );
    tester.pumpComponent(
      SdkTree(id: 'files', label: 'Files', controller: c, viewportExtent: 100),
    );
    await pumpEventQueue();
    expect(
      web.document.querySelectorAll('[role=treeitem]').length,
      lessThan(40),
    );
    final root = web.document.getElementById('files-src') as web.HTMLElement;
    root.focus();
    root.dispatchEvent(
      web.KeyboardEvent(
        'keydown',
        web.KeyboardEventInit(key: 'End', bubbles: true),
      ),
    );
    await pumpEventQueue();
    final leaf = web.document.getElementById('files-f149')!;
    expect(web.document.activeElement, leaf);
    expect(leaf.getAttribute('aria-level'), '2');
    expect(leaf.getAttribute('aria-posinset'), '150');
    expect(leaf.getAttribute('aria-setsize'), '150');
  });
  testClient(
    'finding nested content expands ancestors and loading a branch updates its accessible state',
    (tester) async {
      final load = Completer<List<TreeItem>>();
      final c = TreeController(
        treeFromPaths(['src/widgets/text', 'docs/']),
        loadChildren: (_, __) => load.future,
      );
      tester.pumpComponent(
        SdkTree(
          id: 'files',
          label: 'Files',
          controller: c,
          hiddenUntilFound: true,
        ),
      );
      await pumpEventQueue();
      final inner = web.document
          .getElementById('files-src%2Fwidgets')!
          .querySelector('[role=group]')!;
      inner.dispatchEvent(web.Event('beforematch'));
      await pumpEventQueue();
      expect(c.visible, contains('src/widgets/text'));
      c.toggleBranch('docs');
      await pumpEventQueue();
      final docs = web.document.getElementById('files-docs')!;
      expect(docs.getAttribute('aria-busy'), 'true');
      load.complete([TreeItem('docs/start', 'Start')]);
      await pumpEventQueue();
      expect(docs.getAttribute('aria-expanded'), 'true');
      expect(docs.hasAttribute('aria-busy'), false);
      expect(
        web.document
            .getElementById('files-docs%2Fstart')
            ?.getAttribute('aria-label'),
        'Start',
      );
      c.dispose();
    },
  );
}
