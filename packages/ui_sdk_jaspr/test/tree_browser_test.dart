@TestOn('browser')
library;

// Jaspr's HTML elements are lowercase classes (label, form, option, a, b,
// i, p, s...), so short parameter names here shadow them on purpose.
// ignore_for_file: avoid_types_as_parameter_names

import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;
import 'package:universal_web/js_interop.dart';

void main() {
  testClient('row action details retain their input event and its modifiers', (
    tester,
  ) async {
    final actions = <ActionDetails>[];
    final tree = TreeController([
      TreeItem('a', 'File'),
    ], onActionWithDetails: (_, details) => actions.add(details));
    tester.pumpComponent(
      SdkTree(id: 'files', label: 'Files', controller: tree),
    );
    await pumpEventQueue();
    final row = web.document.getElementById('files-a')!;
    final click = web.MouseEvent(
      'click',
      web.MouseEventInit(bubbles: true, shiftKey: true),
    );
    row.querySelector('[data-tree-row]')!.dispatchEvent(click);
    expect(actions.single.input.event, same(click));
    expect(actions.single.input.shift, isTrue);
    expect(actions.single.source, ChangeSource.programmatic);
    final enter = web.KeyboardEvent(
      'keydown',
      web.KeyboardEventInit(key: 'Enter', bubbles: true),
    );
    withChangeSource(ChangeSource.agent, () => row.dispatchEvent(enter));
    expect(actions.last.input.event, same(enter));
    expect(actions.last.source, ChangeSource.agent);
    expect(actions, hasLength(2));
  });

  testClient(
    'snapshots list mounted tree rows in DOM order while queries include collapsed data',
    (tester) async {
      final registry = ObservationRegistry();
      final tree = TreeController([
        TreeItem('a', 'Folder', children: [TreeItem('file', 'Résumé')]),
        TreeItem('b', 'b', disabled: true),
      ]);
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: SdkTree(
            label: 'Files',
            id: 'listed-tree',
            controller: tree,
            keepMounted: true,
            rowBuilder: (node) => span([.text('Row ${node.label}')]),
          ),
        ),
      );
      await pumpEventQueue();
      final a = web.document.getElementById('listed-tree-a')!,
          b = web.document.getElementById('listed-tree-b')!;
      a.parentElement!.insertBefore(b, a);
      final snapshot = registry.snapshot(itemLimit: 1).single;
      expect(snapshot.items.single.label, 'Row b');
      expect(snapshot.items.single.disabled, true);
      expect(snapshot.moreItems, 1);
      expect(
        registry.query(within: 'Files').single.items.map((row) => row.value),
        ['a', 'file', 'b'],
      );
      expect(
        (await registry.act([
          AgentStep('Files', 'setValue', ['resume']),
        ])).status,
        AgentStatus.completed,
      );
      expect(tree.selected, ['file']);
      expect(tree.expanded, isEmpty);
      tree.expand('a');
      await pumpEventQueue();
      expect(
        registry.snapshot().single.items.map((row) => row.label),
        contains('Résumé'),
      );
    },
  );

  testClient(
    'row Enter activates its native label link once and preserves authored tab stops',
    (tester) async {
      final original = web.window.location.href;
      addTearDown(() => web.window.history.replaceState(null, '', original));
      final actions = <String>[], clicks = <String>[];
      final tree = TreeController([
        TreeItem('a', 'Page'),
        TreeItem('b', 'Other'),
        TreeItem('d', 'Locked', disabled: true),
      ], onAction: actions.add);
      tester.pumpComponent(
        SdkTree(
          id: 'linked',
          label: 'Pages',
          controller: tree,
          rowBuilder: (node) => a(
            href: '#page-${node.value}',
            attributes: {if (node.value == 'b') 'tabindex': '0'},
            events: {'click': (_) => clicks.add(node.value)},
            [.text(node.label)],
          ),
        ),
      );
      await pumpEventQueue();
      web.HTMLElement el(String id) =>
          web.document.getElementById(id) as web.HTMLElement;
      web.HTMLAnchorElement link(String id) =>
          el(id).querySelector('a') as web.HTMLAnchorElement;
      expect(link('linked-a').getAttribute('tabindex'), '-1');
      expect(link('linked-b').getAttribute('tabindex'), '0');
      final row = el('linked-a');
      row.focus();
      row.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: 'Enter', bubbles: true, cancelable: true),
        ),
      );
      await pumpEventQueue();
      expect(web.window.location.hash, '#page-a');
      expect(actions, ['a']);
      expect(clicks, ['a']);
      expect(tree.selected, ['a']);
      link('linked-d').click();
      await pumpEventQueue();
      expect(web.window.location.hash, '#page-a');
      expect(actions, ['a']);
    },
  );

  testClient(
    'row presses preserve inline editors and leave nested trees their own keyboard and pointer events',
    (tester) async {
      final outer = TreeController([
        TreeItem('edit', 'Rename'),
        TreeItem('nested', 'Nested'),
      ], mode: TreeMode.multiple);
      final inner = TreeController([
        TreeItem('child', 'Child'),
      ], mode: TreeMode.none);
      tester.pumpComponent(
        SdkTree(
          id: 'outer-tree',
          label: 'Outer',
          controller: outer,
          rowBuilder: (node) => node.value == 'edit'
              ? input(id: 'rename', type: InputType.text)
              : SdkTree(id: 'inner-tree', label: 'Inner', controller: inner),
        ),
      );
      await pumpEventQueue();
      final editor =
          web.document.getElementById('rename') as web.HTMLInputElement;
      editor.focus();
      editor.click();
      expect(web.document.activeElement, editor);
      expect(outer.selected, ['edit']);
      web.KeyboardEvent key(web.Element target, String name) {
        final event = web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: name, cancelable: true, bubbles: true),
        );
        target.dispatchEvent(event);
        return event;
      }

      expect(key(editor, 'ArrowDown').defaultPrevented, false);
      expect(outer.active, 'edit');
      final child =
          web.document.getElementById('inner-tree-child') as web.HTMLElement;
      child.focus();
      (child.querySelector('[data-slot=tree-label]') as web.HTMLElement)
          .click();
      expect(key(child, ' ').defaultPrevented, false);
      await pumpEventQueue();
      expect(web.document.activeElement, child);
      expect(outer.active, 'edit');
      expect(outer.selected, ['edit']);
    },
  );

  testClient(
    'tree announces loading and failure with the rendered branch label and allows silencing retries',
    (tester) async {
      final loads = <Completer<List<TreeItem>>>[],
          events = <TreeAnnouncement>[];
      var muted = false;
      final tree = TreeController(
        [TreeItem('r', 'r', children: [])],
        loadChildren: (_, _) {
          final load = Completer<List<TreeItem>>();
          loads.add(load);
          return load.future;
        },
      );
      tester.pumpComponent(
        SdkTree(
          id: 'speech',
          controller: tree,
          label: 'Files',
          rowBuilder: (_) => span([.text('Remote files')]),
          announcement: (event) {
            events.add(event);
            return muted ? null : event.defaultText;
          },
        ),
      );
      await pumpEventQueue();
      final branch = web.document.getElementById('speech-r') as web.HTMLElement;
      branch.focus();
      tree.expand('r');
      await Future<void>.delayed(const Duration(milliseconds: 150));
      final region = web.document.querySelector('[data-ui-sdk-announcer=""]')!;
      expect(region.textContent, 'Loading');
      loads.single.completeError(StateError('offline'));
      await Future<void>.delayed(const Duration(milliseconds: 150));
      expect(region.textContent, "Couldn't load Remote files.");
      expect(events.last.label, 'Remote files');
      expect(events.last.value, 'r');
      muted = true;
      tree.expand('r');
      tree.collapse('r');
      loads.last.completeError(StateError('cancelled'));
      await Future<void>.delayed(const Duration(milliseconds: 150));
      expect(region.textContent, "Couldn't load Remote files.");
      expect(events.map((e) => e.type), [
        TreeAnnouncementType.loading,
        TreeAnnouncementType.loadFailed,
        TreeAnnouncementType.loading,
      ]);
    },
  );

  for (final virtual in [false, true]) {
    testClient(
      'controlled reveal focuses a nested row from outside the tree (virtual=$virtual)',
      (tester) async {
        final requests = <List<String>>[];
        final tree = TreeController(
          treeFromPaths([for (var i = 0; i < 80; i++) 'folder/row$i']),
          controlledExpansion: true,
          onExpand: (event) => requests.add(event.value),
        );
        tester.pumpComponent(
          div([
            button(id: 'outside-reveal', [.text('Outside')]),
            SdkTree(
              id: 'reveal',
              controller: tree,
              label: 'Files',
              viewportExtent: virtual ? 100 : null,
            ),
          ]),
        );
        await pumpEventQueue();
        final outside =
            web.document.getElementById('outside-reveal') as web.HTMLElement;
        outside.focus();
        expect(tree.reveal('folder/row79'), true);
        expect(web.document.activeElement, outside);
        tree.syncExpanded(requests.single);
        await pumpEventQueue();
        expect(web.document.activeElement?.id, 'reveal-folder%2Frow79');
        expect(tree.selected, isEmpty);
      },
    );
  }

  testClient('typeahead follows rendered labels and skips hidden hints', (
    tester,
  ) async {
    final tree = TreeController([
      TreeItem('a', 'First'),
      TreeItem('b', 'Second'),
    ]);
    tester.pumpComponent(
      SdkTree(
        id: 'search-tree',
        label: 'Places',
        controller: tree,
        rowBuilder: (node) => span([
          span(attributes: {'aria-hidden': 'true'}, [.text('Shortcut')]),
          .text(node.value == 'a' ? 'Paris' : 'Zürich'),
        ]),
      ),
    );
    await pumpEventQueue();
    final row = web.document.getElementById('search-tree-a') as web.HTMLElement;
    row.focus();
    row.dispatchEvent(
      web.KeyboardEvent(
        'keydown',
        web.KeyboardEventInit(key: 'z', bubbles: true),
      ),
    );
    await pumpEventQueue();
    expect(tree.active, 'b');
    expect(web.document.activeElement?.id, 'search-tree-b');
  });

  testClient(
    'disabled fieldsets preserve optional row focus and exempt the first legend',
    (tester) async {
      final registry = ObservationRegistry();
      final tree = TreeController(
        treeFromPaths(['a/one', 'b/two']),
        automatic: true,
        checkable: true,
      );
      final legendTree = TreeController([TreeItem('x', 'X')]);
      final skip = TreeController([
        TreeItem('y', 'Y'),
      ], focusableWhenDisabled: false);
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: fieldset(id: 'tree-set', [
            legend([
              SdkTree(
                id: 'legend-tree',
                label: 'Legend',
                controller: legendTree,
              ),
            ]),
            SdkTree(id: 'inside', label: 'Folders', controller: tree),
            SdkTree(id: 'skip', label: 'Skip', controller: skip),
          ]),
        ),
      );
      await pumpEventQueue();
      web.HTMLElement el(String id) =>
          web.document.getElementById(id) as web.HTMLElement;
      final set = el('tree-set') as web.HTMLFieldSetElement;
      set.disabled = true;
      await pumpEventQueue();
      expect(el('inside').getAttribute('aria-disabled'), 'true');
      final a = el('inside-a'), b = el('inside-b');
      expect(a.matches('[data-disabled][aria-disabled=true]'), true);
      expect(a.tabIndex, 0);
      expect(el('skip-y').tabIndex, -1);
      expect(el('legend-tree').hasAttribute('data-disabled'), false);
      a.focus();
      a.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: 'ArrowDown', bubbles: true),
        ),
      );
      await pumpEventQueue();
      expect(tree.active, 'b');
      expect(web.document.activeElement, b);
      for (final part in ['indicator', 'checkbox', 'label']) {
        (b.querySelector('[data-slot=tree-$part]') as web.HTMLElement).click();
      }
      expect(tree.expanded, isEmpty);
      expect(tree.selected, isEmpty);
      expect(tree.checkState('b'), CheckState.unchecked);
      Future<AgentStatus> expand() async => (await registry.act([
        AgentStep('Folders', 'expand', ['b']),
      ])).status;
      expect(await expand(), AgentStatus.unavailable);
      set.disabled = false;
      await pumpEventQueue();
      expect(el('inside').hasAttribute('data-disabled'), false);
      expect(el('skip-y').tabIndex, 0);
      expect(await expand(), AgentStatus.completed);
      expect(tree.expanded, ['b']);
    },
  );

  testClient('closed groups can inherit or override mounting and page search', (
    tester,
  ) async {
    final tree = TreeController(treeFromPaths(['a/one', 'b/two', 'c/three']));
    tester.pumpComponent(
      SdkTree(
        id: 'group-options',
        label: 'Files',
        controller: tree,
        keepMounted: true,
        hiddenUntilFound: true,
        keepGroupMounted: (value) => value == 'c' ? false : null,
        findGroupInPage: (value) => value == 'a' ? null : false,
      ),
    );
    await pumpEventQueue();
    web.Element? group(String v) =>
        web.document.getElementById('group-options-$v:group');
    final searchable = group('a')!, retained = group('b')!;
    expect(searchable.getAttribute('hidden'), 'until-found');
    expect(retained.getAttribute('hidden'), '');
    expect(group('c'), isNull);
    searchable.dispatchEvent(web.Event('beforematch'));
    await pumpEventQueue();
    expect(tree.expanded, ['a']);
    expect(group('a'), searchable);
    expect(searchable.hasAttribute('hidden'), false);
    expect(group('b'), retained);
    tree.setExpanded(['c']);
    await pumpEventQueue();
    expect(group('c')!.hasAttribute('hidden'), false);
  });

  testClient('row parts expose local state and name each item from its label', (
    tester,
  ) async {
    final tree = TreeController(
      [
        TreeItem(
          'parent',
          'Parent',
          children: [TreeItem('one', 'One'), TreeItem('two', 'Two')],
        ),
        TreeItem('locked', 'Locked', disabled: true),
      ],
      expanded: ['parent'],
      selected: ['parent'],
      checked: ['one'],
      current: 'one',
      checkable: true,
    );
    tester.pumpComponent(
      SdkTree(
        id: 'parts',
        label: 'Files',
        controller: tree,
        rowBuilder: (node) => span([.text('File ${node.label}')]),
      ),
    );
    await pumpEventQueue();
    web.HTMLElement el(String id) =>
        web.document.getElementById(id) as web.HTMLElement;
    final parent = el('parts-parent'), child = el('parts-one');
    web.Element part(web.Element row, String slot) =>
        row.querySelector('[data-slot=tree-$slot]')!;
    expect(el('parts').getAttribute('data-slot'), 'tree-root');
    expect(parent.getAttribute('data-slot'), 'tree-item');
    for (final node in [
      parent,
      part(parent, 'indicator'),
      part(parent, 'label'),
    ]) {
      expect(
        node.matches(
          '[data-branch][data-level="1"][data-expanded][data-selected]',
        ),
        true,
      );
      expect(node.hasAttribute('data-current'), false);
    }
    expect(parent.style.getPropertyValue('--tree-level'), '1');
    expect(child.style.getPropertyValue('--tree-level'), '2');
    expect(el(child.getAttribute('aria-labelledby')!).textContent, 'File One');
    expect(
      part(child, 'label').matches('[data-current][data-level="2"]'),
      true,
    );
    expect(part(child, 'label').hasAttribute('data-selected'), false);
    expect(
      part(
        parent,
        'checkbox',
      ).matches('[data-indeterminate][aria-hidden=true]'),
      true,
    );
    expect(child.matches('[data-checked][aria-checked=true]'), true);
    expect(
      part(
        el('parts-locked'),
        'checkbox',
      ).matches('[data-disabled][data-unchecked]'),
      true,
    );
    tree.toggleCheck('two');
    tree.setSelected(['two']);
    await pumpEventQueue();
    expect(part(parent, 'checkbox').hasAttribute('data-indeterminate'), false);
    expect(parent.hasAttribute('data-checked'), true);
    expect(part(parent, 'indicator').hasAttribute('data-selected'), false);
    expect(part(el('parts-two'), 'label').hasAttribute('data-selected'), true);
  });
  for (final destination in ['stay', 'other row', 'outside']) {
    testClient(
      'a second forward arrow waits for lazy children and respects focus ($destination)',
      (tester) async {
        final result = Completer<List<TreeItem>>();
        var loads = 0;
        final tree = TreeController(
          [TreeItem('r', 'Remote', children: []), TreeItem('s', 'Sibling')],
          automatic: true,
          loadChildren: (_, _) {
            loads++;
            return result.future;
          },
        );
        tester.pumpComponent(
          div([
            SdkTree(id: 'lazy', label: 'Files', controller: tree),
            button(id: 'outside', [.text('Elsewhere')]),
          ]),
        );
        await pumpEventQueue();
        web.HTMLElement el(String id) =>
            web.document.getElementById(id) as web.HTMLElement;
        final branch = el('lazy-r');
        branch.focus();
        void key(String name) => branch.dispatchEvent(
          web.KeyboardEvent(
            'keydown',
            web.KeyboardEventInit(key: name, bubbles: true, cancelable: true),
          ),
        );
        key('ArrowRight');
        key('ArrowRight');
        expect(loads, 1);
        expect(tree.loading('r'), true);
        if (destination == 'outside') {
          el('outside').focus();
        } else if (destination == 'other row') {
          key('ArrowDown');
        }
        await pumpEventQueue();
        result.complete([TreeItem('c', 'Child')]);
        await pumpEventQueue();
        expect(tree.expanded, ['r']);
        final wanted = switch (destination) {
          'stay' => 'lazy-c',
          'other row' => 'lazy-s',
          _ => 'outside',
        };
        expect(web.document.activeElement, el(wanted));
        expect(tree.selected, switch (destination) {
          'stay' => ['c'],
          'other row' => ['s'],
          _ => <String>[],
        });
      },
    );
  }

  testClient(
    'Alt and the logical arrow or indicator expand and collapse the focused subtree',
    (tester) async {
      final reasons = <TreeReason>[];
      final tree = TreeController(
        treeFromPaths(['src/widgets/text', 'docs/page']),
        onExpand: (change) => reasons.add(change.reason),
      );
      tester.pumpComponent(
        SdkTree(id: 'deep', label: 'Files', controller: tree),
      );
      await pumpEventQueue();
      final branch = web.document.getElementById('deep-src') as web.HTMLElement;
      branch.dir = 'rtl';
      branch.focus();
      final event = web.KeyboardEvent(
        'keydown',
        web.KeyboardEventInit(
          key: 'ArrowLeft',
          altKey: true,
          bubbles: true,
          cancelable: true,
        ),
      );
      branch.dispatchEvent(event);
      await pumpEventQueue();
      expect(event.defaultPrevented, true);
      expect(tree.expanded, ['src', 'src/widgets']);
      expect(web.document.activeElement, branch);
      expect(
        web.document.getElementById('deep-src%2Fwidgets%2Ftext'),
        isNotNull,
      );
      branch
          .querySelector('[data-indicator]')!
          .dispatchEvent(
            web.MouseEvent(
              'click',
              web.MouseEventInit(altKey: true, bubbles: true),
            ),
          );
      await pumpEventQueue();
      expect(tree.expanded, isEmpty);
      expect(reasons, [TreeReason.navigation, TreeReason.indicatorPress]);
    },
  );

  testClient(
    'tree group retains its child through exit, restores focus, and reopens the same node',
    (tester) async {
      final tree = TreeController(
        treeFromPaths(['src/widget']),
        expanded: ['src'],
      );
      final css = web.HTMLStyleElement()
        ..textContent = """
      @keyframes group-exit { from {opacity:1} to {opacity:0} }
      [data-slot=tree-group][data-ending-style] { animation:group-exit 10s linear }
    """;
      web.document.head!.append(css);
      addTearDown(() => css.remove());
      tester.pumpComponent(
        SdkTree(id: 'animated', label: 'Files', controller: tree),
      );
      await pumpEventQueue();
      final branch = web.document.getElementById('animated-src')!;
      final child = web.document.getElementById(
        'animated-src%2Fwidget',
      ) as web.HTMLElement;
      final group = branch.querySelector('[role=group]') as web.HTMLElement;
      expect(group.style.getPropertyValue('--tree-group-height'), 'auto');
      child.focus();
      tree.setExpanded([]);
      await pumpEventQueue();
      expect(web.document.activeElement, branch);
      expect(child.isConnected, true);
      expect(group.hasAttribute('inert'), true);
      expect(group.getAnimations().toDart, isNotEmpty);
      tree.revealBranch('src');
      await pumpEventQueue();
      expect(web.document.getElementById(child.id), child);
      expect(group.hasAttribute('inert'), false);
      tree.setExpanded([]);
      await pumpEventQueue();
      group.getAnimations().toDart.single.finish();
      await pumpEventQueue();
      expect(child.isConnected, false);
    },
  );

  testClient(
    "a group that leaves the page during its exit doesn't come back with its item",
    (tester) async {
      final files = treeFromPaths(['docs/a.md']);
      final tree = TreeController(files, expanded: ['docs']);
      final css = web.HTMLStyleElement()
        ..textContent = """
      @keyframes leaving-exit { from {opacity:1} to {opacity:0} }
      [data-slot=tree-group][data-ending-style] { animation:leaving-exit 10s linear }
    """;
      web.document.head!.append(css);
      addTearDown(() => css.remove());
      tester.pumpComponent(
        SdkTree(id: 'leaving', label: 'Files', controller: tree),
      );
      await pumpEventQueue();
      tree.setExpanded([]);
      await pumpEventQueue();
      expect(web.document.querySelector('#leaving [role=group]'), isNotNull);
      tree.replaceItems([]);
      await pumpEventQueue();
      tree.replaceItems(files);
      await pumpEventQueue();
      expect(
        web.document.querySelectorAll('#leaving [role=treeitem]').length,
        1,
      );
      expect(web.document.querySelector('#leaving [role=group]'), isNull);
    },
  );

  testClient(
    'a vetoed fragment match keeps the tree branch hidden and findable',
    (tester) async {
      final original = web.window.location.href;
      addTearDown(() => web.window.history.replaceState(null, '', original));
      var veto = true;
      final reasons = <TreeReason>[];
      final tree = TreeController(
        treeFromPaths(['src/first', 'src/second']),
        onExpand: (change) {
          reasons.add(change.reason);
          if (veto) change.cancel();
        },
      );
      tester.pumpComponent(
        SdkTree(
          id: 'findtree',
          label: 'Files',
          controller: tree,
          hiddenUntilFound: true,
        ),
      );
      await pumpEventQueue();
      final group = web.document.querySelector('[data-slot=tree-group]')!;
      for (final (i, label) in ['first', 'second'].indexed) {
        // The DOM id contains an encoded slash. Encode the id for the fragment.
        web.window.location.hash = Uri.encodeComponent('findtree-src%2F$label');
        for (var n = 0; n < 80 && reasons.length <= i; n++) {
          await Future<void>.delayed(const Duration(milliseconds: 25));
        }
        await pumpEventQueue();
        expect(reasons.length, i + 1);
        expect(group.getAttribute('hidden'), veto ? 'until-found' : null);
        expect(tree.isExpanded('src'), !veto);
        veto = false;
      }
      expect(reasons, [TreeReason.findInPage, TreeReason.findInPage]);
    },
  );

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
