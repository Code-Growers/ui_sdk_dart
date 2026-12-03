import 'disclosure_panel.dart';
import 'dom_tree.dart' show activeElementInTree, elementInTree, hasTreeFocus;
import 'dom_observation.dart'
    show observationRootName, nativeObservationSections;
import 'virtual_list.dart';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/web.dart' as web;

import 'controller_view.dart';

class SdkTree extends StatefulComponent {
  const SdkTree({
    super.key,
    required this.controller,
    required this.id,
    this.label = '',
    this.labelledBy,
    this.rowBuilder,
    this.keepMounted = false,
    this.viewportExtent,
    this.hiddenUntilFound = false,
  });
  final double? viewportExtent;
  final TreeController controller;
  final String id, label;
  final String? labelledBy;
  final bool keepMounted, hiddenUntilFound;
  final Component Function(TreeItem)? rowBuilder;
  @override
  State<SdkTree> createState() => _TreeState();
}

class _TreeState extends State<SdkTree> {
  final observationRoot = GlobalNodeKey<web.HTMLElement>();
  TreeWindow? window;
  final clock = Stopwatch()..start();
  TreeController get c => component.controller;
  String id(String v) => '${component.id}-${Uri.encodeComponent(v)}';
  void focus() {
    final active = c.active, root = observationRoot.currentNode;
    if (active != null && root != null)
      (elementInTree(root, id(active)) as web.HTMLElement?)?.focus();
  }

  void syncActiveFocus() {
    if (!kIsWeb) return;
    final root = observationRoot.currentNode;
    if (root == null) return;
    final element = activeElementInTree(root);
    final active = c.active;
    if (element == null ||
        active == null ||
        element.id == id(active) ||
        element.getAttribute('role') != 'treeitem' ||
        element.closest('[role=tree]') != root)
      return;
    context.binding.addPostFrameCallback(() {
      if (!mounted) return;
      final now = activeElementInTree(root);
      if (now == element ||
          !element.isConnected &&
              (now == null || now == root.ownerDocument?.body))
        focus();
    });
  }

  @override
  void initState() {
    super.initState();
    if (component.viewportExtent != null) window = TreeWindow(c);
    c.addListener(syncActiveFocus);
  }

  @override
  void didUpdateComponent(SdkTree old) {
    super.didUpdateComponent(old);
    if (old.controller != c ||
        (old.viewportExtent == null) != (component.viewportExtent == null)) {
      window?.dispose();
      window = component.viewportExtent == null ? null : TreeWindow(c);
    }
    if (old.controller != c) {
      old.controller.removeListener(syncActiveFocus);
      c.addListener(syncActiveFocus);
    }
  }

  @override
  void dispose() {
    window?.dispose();
    c.removeListener(syncActiveFocus);
    super.dispose();
  }

  Component row(TreeItem node, int depth, int pos, int count) {
    final v = node.value;
    final status = c.checkState(v);
    return div(
      key: ValueKey(v),
      id: id(v),
      attributes: {
        'role': 'treeitem',
        if (c.loading(v)) ...{'aria-busy': 'true', 'data-loading': ''},
        if (c.pending(v)) ...{'aria-busy': 'true', 'data-pending': ''},
        if (c.loadError(v) != null || c.actionError(v) != null)
          'data-failed': '',
        'aria-label': node.label,
        'data-value': v,
        'tabindex': c.active == v ? '0' : '-1',
        'aria-level': '$depth',
        if (window != null)
          'style': 'padding-inline-start:${(depth - 1) * 16}px',
        'aria-posinset': '$pos',
        'aria-setsize': '$count',
        if (node.branch) 'aria-expanded': '${c.isExpanded(v)}',
        if (c.mode != TreeMode.none) 'aria-selected': '${c.isSelected(v)}',
        if (c.checkable)
          'aria-checked': status == CheckState.mixed
              ? 'mixed'
              : '${status == CheckState.checked}',
        if (c.current == v) 'aria-current': 'page',
        if (c.isDisabled(v)) 'aria-disabled': 'true',
      },
      events: {
        'focus': (_) => c.focus(v),
        'blur': (_) => c.cancelPendingNavigation(),
        'keydown': (e) {
          final k = e as web.KeyboardEvent;
          if (k.defaultPrevented || k.isComposing) return;
          final root = k.currentTarget as web.HTMLElement;
          final requestingController = c;
          if (requestingController.key(
            k.key,
            alt: k.altKey,
            stillFocused: () =>
                mounted && requestingController == c && hasTreeFocus(root),
            shift: k.shiftKey,
            modifier: k.ctrlKey || k.metaKey,
            rtl: web.window.getComputedStyle(root).direction == 'rtl',
            elapsed: clock.elapsed,
          )) {
            k.preventDefault();
            k.stopPropagation();
          }
        },
      },
      [
        div(
          attributes: {'data-tree-row': ''},
          events: {
            'click': (e) {
              final k = e as web.MouseEvent;
              c.press(v, shift: k.shiftKey, modifier: k.metaKey || k.ctrlKey);
              focus();
            },
          },
          [
            if (node.branch)
              span(
                attributes: {'aria-hidden': 'true', 'data-indicator': ''},
                events: {
                  'click': (e) {
                    e.stopPropagation();
                    c.focus(v);
                    c.toggleBranch(v, recursive: (e as web.MouseEvent).altKey);
                    focus();
                  },
                },
                [.text(c.isExpanded(v) ? '▾' : '▸')],
              ),
            if (c.checkable)
              span(
                attributes: {'aria-hidden': 'true', 'data-checkbox': ''},
                events: {
                  'click': (e) {
                    e.stopPropagation();
                    c.focus(v);
                    c.toggleCheck(v);
                    focus();
                  },
                },
                [
                  .text(switch (status) {
                    CheckState.checked => '☑',
                    CheckState.mixed => '⊟',
                    CheckState.unchecked => '☐',
                  }),
                ],
              ),
            component.rowBuilder?.call(node) ?? Component.text(node.label),
          ],
        ),
        if (window == null && node.branch)
          DisclosurePanel(
            key: ValueKey(v),
            id: '${id(v)}:group',
            slot: 'tree-group',
            attributes: const {'role': 'group'},
            open: c.isExpanded(v),
            keepMounted: component.keepMounted,
            hiddenUntilFound: component.hiddenUntilFound,
            animateOnToggle: true,
            focusTrigger: () =>
                (web.document.getElementById(id(v)) as web.HTMLElement?)?.focus(
                  web.FocusOptions(preventScroll: true),
                ),
            onReveal: () => c.revealBranch(v, reason: TreeReason.findInPage),
            builder: () => Component.fragment([
              for (final (i, n) in node.children!.indexed)
                row(n, depth + 1, i + 1, node.children!.length),
            ]),
          ),
      ],
    );
  }

  @override
  Component build(BuildContext context) => ControllerView<List<String>>(
    controller: c,
    bindObservation: (binding, registry) => binding.bind(
      registry,
      c,
      component: 'tree',
      extraActions: c.observationActions,
      key: 'selected',
      action: 'setSelected',
      read: () => c.selected,
      write: (values) =>
          values.toSet().length == values.length &&
          values.every(c.containsItem) &&
          {...values, ...c.selected}.every(
            (id) =>
                values.contains(id) == c.selected.contains(id) ||
                !c.isDisabled(id),
          ) &&
          c.setSelected(values),
      locked: () => c.disabled,
      label: component.label,
      resolveLabel: () =>
          observationRootName(observationRoot.currentNode, component.label),
      resolveSections: () =>
          nativeObservationSections(observationRoot.currentNode),
    ),
    builder: () => div(
      key: observationRoot,
      id: component.id,
      attributes: {
        'role': 'tree',
        if (component.label.isNotEmpty) 'aria-label': component.label,
        if (component.labelledBy case final ids?) 'aria-labelledby': ids,
        if (c.mode == TreeMode.multiple) 'aria-multiselectable': 'true',
      },
      [
        if (window case final view?)
          SdkVirtualList(
            id: '${component.id}-viewport',
            label: component.label,
            role: 'presentation',
            itemRole: 'presentation',
            extent: component.viewportExtent!,
            controller: view.layout,
            findable: component.hiddenUntilFound
                ? (index) => view.rows[index].item.label
                : null,
            itemBuilder: (entry) {
              final r = view.rows[entry.index];
              return row(r.item, r.level, r.position, r.siblings);
            },
          )
        else
          for (final (i, n) in c.roots.indexed)
            row(n, 1, i + 1, c.roots.length),
        if (c.announcement.isNotEmpty)
          span(attributes: {'role': 'status'}, [.text(c.announcement)]),
      ],
    ),
  );
}
