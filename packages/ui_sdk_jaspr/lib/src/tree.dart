import 'input_event.dart' show isKeyEvent;
import 'client_render.dart';
import 'announce.dart';
import 'shortcuts.dart' show appleShortcuts, isTypingTarget;
import 'disclosure_panel.dart';
import 'fieldset_state.dart';
import 'dom_tree.dart'
    show activeElementInTree, elementInTree, hasTreeFocus, typeaheadLabel;
import 'item_marks.dart';
import 'dom_observation.dart'
    show
        agentChoiceConfirm,
        agentConfirm,
        nativeAccessibleName,
        observationRootName,
        nativeObservationSections,
        visibleObservationChoice,
        disabledObservationChoice;
import 'virtual_list.dart';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/web.dart' as web;
import 'package:universal_web/js_interop.dart';

import 'controller_view.dart';
import 'input_source.dart';

class SdkTree extends StatefulComponent {
  const SdkTree({
    super.key,
    required this.controller,
    required this.id,
    this.label = '',
    this.labelledBy,
    this.rowBuilder,
    this.keepMounted = false,
    this.keepGroupMounted,
    this.announcement,
    this.viewportExtent,
    this.hiddenUntilFound = false,
    this.findGroupInPage,
  });

  /// Overrides [keepMounted] for a nested branch. Null uses the tree default.
  final bool? Function(String value)? keepGroupMounted;

  /// Formats screen-reader feedback for a branch. Return null to silence the event.
  final String? Function(TreeAnnouncement)? announcement;

  final double? viewportExtent;
  final TreeController controller;
  final String id, label;
  final String? labelledBy;
  final bool keepMounted, hiddenUntilFound;

  /// Overrides [hiddenUntilFound] for a nested branch. Null uses the tree default.
  final bool? Function(String value)? findGroupInPage;
  final Component Function(TreeItem)? rowBuilder;
  @override
  State<SdkTree> createState() => _TreeState();
}

class _TreeState extends State<SdkTree> with FieldsetState<SdkTree> {
  final input = InputSource();
  final observationRoot = GlobalNodeKey<web.HTMLElement>();
  @override
  web.HTMLElement? get fieldsetControl => observationRoot.currentNode;
  TreeWindow? window;
  final clock = Stopwatch()..start();
  final marks = ItemMarks();
  TreeController get c => component.controller;

  // The rows an agent's step changes, those of collapsed branches and outside
  // the rendered window too.
  Future<AgentItemMarks> readMarks(Set<String> values, String? region) =>
      marks.read({
        for (final value in values)
          if (c.containsItem(value))
            value: [
              (
                element: web.document.getElementById(id(value)),
                build: () => component.rowBuilder?.call(c.item(value)),
              ),
            ],
      }, region: region);
  String id(String v) => '${component.id}-${Uri.encodeComponent(v)}';
  String labelForSearch(String value) {
    final root = observationRoot.currentNode;
    return typeaheadLabel(
      root == null ? null : elementInTree(root, '${id(value)}:label'),
      c.item(value).label,
    );
  }

  void announceBranch(TreeAnnouncement change) {
    if (!kIsWeb) return;
    final root = observationRoot.currentNode;
    if (root == null) return;
    if (change.focusOnly &&
        (!appleShortcuts ||
            activeElementInTree(root)?.id != id(change.value))) {
      return;
    }
    final label = labelForSearch(change.value);
    final event = TreeAnnouncement(change.type, change.value, label);
    final formatter = component.announcement;
    final text = formatter == null ? event.defaultText : formatter(event);
    if (text != null) announce(text, document: root.ownerDocument);
  }

  static const labelLink = '[data-slot=tree-label] > a[href]:only-child';
  web.MutationObserver? linkObserver;

  void bindLabelLinks() {
    if (!mounted || !kIsWeb) return;
    linkObserver?.disconnect();
    final root = observationRoot.currentNode;
    if (root == null || component.rowBuilder == null) return;
    void update() {
      final links = root.querySelectorAll('$labelLink:not([tabindex])');
      for (var i = 0; i < links.length; i++) {
        final link = links.item(i) as web.HTMLAnchorElement;
        if (link.closest('[role=tree]') == root) link.tabIndex = -1;
      }
    }

    update();
    linkObserver = web.MutationObserver((() => update()).toJS)
      ..observe(
        root,
        web.MutationObserverInit(
          childList: true,
          subtree: true,
          attributes: true,
          attributeFilter: ['href'.toJS, 'tabindex'.toJS].toJS,
        ),
      );
  }

  void focus() {
    final active = c.active, root = observationRoot.currentNode;
    if (active != null && root != null) {
      (elementInTree(root, id(active)) as web.HTMLElement?)?.focus();
    }
  }

  late int lastFocusRequest;

  void syncActiveFocus() {
    if (!kIsWeb) return;
    final root = observationRoot.currentNode;
    if (root == null) return;
    final controller = c, active = c.active;
    if (lastFocusRequest != c.focusRequest) {
      lastFocusRequest = c.focusRequest;
      context.binding.addPostFrameCallback(() {
        if (!mounted ||
            controller != c ||
            active == null ||
            c.active != active) {
          return;
        }
        final row = elementInTree(root, id(active)) as web.HTMLElement?;
        row?.focus(web.FocusOptions(preventScroll: true));
        row?.scrollIntoView(web.ScrollIntoViewOptions(block: 'nearest'));
      });
      return;
    }
    final element = activeElementInTree(root);
    if (element == null ||
        active == null ||
        element.id == id(active) ||
        element.getAttribute('role') != 'treeitem' ||
        element.closest('[role=tree]') != root) {
      return;
    }
    context.binding.addPostFrameCallback(() {
      if (!mounted) return;
      final now = activeElementInTree(root);
      if (now == element ||
          !element.isConnected &&
              (now == null || now == root.ownerDocument?.body)) {
        focus();
      }
    });
  }

  @override
  void initState() {
    super.initState();
    if (kIsWeb) input.attach();
    if (kIsWeb && component.rowBuilder != null) {
      context.binding.addPostFrameCallback(bindLabelLinks);
    }
    if (component.viewportExtent != null) window = TreeWindow(c);
    lastFocusRequest = c.focusRequest;
    if (rendersOnClient(context)) c.addListener(syncActiveFocus);
    c.addAnnouncementListener(announceBranch);
  }

  @override
  void didUpdateComponent(SdkTree old) {
    super.didUpdateComponent(old);
    if (kIsWeb && (old.rowBuilder == null) != (component.rowBuilder == null)) {
      context.binding.addPostFrameCallback(bindLabelLinks);
    }
    if (old.controller != c ||
        (old.viewportExtent == null) != (component.viewportExtent == null)) {
      window?.dispose();
      window = component.viewportExtent == null ? null : TreeWindow(c);
    }
    if (old.controller != c) {
      old.controller.removeListener(syncActiveFocus);
      old.controller.removeAnnouncementListener(announceBranch);
      lastFocusRequest = c.focusRequest;
      if (rendersOnClient(context)) c.addListener(syncActiveFocus);
      c.addAnnouncementListener(announceBranch);
    }
  }

  @override
  void dispose() {
    if (kIsWeb) input.dispose();
    linkObserver?.disconnect();
    window?.dispose();
    c.removeListener(syncActiveFocus);
    c.removeAnnouncementListener(announceBranch);
    super.dispose();
  }

  Component row(TreeItem node, int depth, int pos, int count) {
    final v = node.value;
    final status = c.checkState(v);
    final disabled = fieldsetDisabled || c.isDisabled(v);
    final checkAttribute = switch (status) {
      CheckState.checked => 'data-checked',
      CheckState.mixed => 'data-indeterminate',
      CheckState.unchecked => 'data-unchecked',
    };
    final labelId = '${id(v)}:label';
    final itemState = {
      'data-level': '$depth',
      if (node.branch) 'data-branch': '',
      if (c.isExpanded(v)) 'data-expanded': '',
      if (c.isSelected(v)) 'data-selected': '',
      if (disabled) 'data-disabled': '',
      if (c.current == v) 'data-current': '',
      if (c.loading(v)) 'data-loading': '',
      if (c.loadError(v) != null || c.actionError(v) != null) 'data-failed': '',
      if (c.pending(v)) 'data-pending': '',
    };
    return div(
      key: ValueKey(v),
      id: id(v),
      attributes: {
        'role': 'treeitem',
        'data-slot': 'tree-item',
        ...itemState,
        if (c.checkable) checkAttribute: '',
        if (c.loading(v) || c.pending(v)) 'aria-busy': 'true',
        'aria-labelledby': labelId,
        'aria-label': node.label,
        'data-value': v,
        'tabindex': c.active == v && (!disabled || c.focusableWhenDisabled)
            ? '0'
            : '-1',
        'aria-level': '$depth',
        'style': [
          '--tree-level:$depth',
          if (window != null) 'padding-inline-start:${(depth - 1) * 16}px',
        ].join(';'),
        'aria-posinset': '$pos',
        'aria-setsize': '$count',
        if (node.branch) 'aria-expanded': '${c.isExpanded(v)}',
        if (c.mode != TreeMode.none) 'aria-selected': '${c.isSelected(v)}',
        if (c.checkable)
          'aria-checked': status == CheckState.mixed
              ? 'mixed'
              : '${status == CheckState.checked}',
        if (c.current == v) 'aria-current': 'page',
        if (disabled) 'aria-disabled': 'true',
      },
      events: {
        'focus': (_) {
          if (!disabled || c.focusableWhenDisabled) c.focus(v);
        },
        'blur': (_) => c.cancelPendingNavigation(),
        'keydown': (e) => InputSource.run(e, () {
          // A keydown with no key, like the one autofill sends, isn't a key.
          if (!isKeyEvent(e)) return;
          final k = e as web.KeyboardEvent;
          if (k.defaultPrevented || k.isComposing) return;
          final root = k.currentTarget as web.HTMLElement;
          final target = k.target;
          if (target != null && target.isA<web.Element>()) {
            final origin = target as web.Element;
            if (origin.closest('[role=treeitem]') != root ||
                origin != root &&
                    origin.isA<web.HTMLElement>() &&
                    isTypingTarget(origin as web.HTMLElement)) {
              return;
            }
          }
          if (k.key == 'Enter' &&
              !k.altKey &&
              !k.metaKey &&
              !k.ctrlKey &&
              component.rowBuilder != null) {
            final link = root.querySelector(
              ':scope > [data-tree-row] > $labelLink',
            ) as web.HTMLAnchorElement?;
            if (link != null) {
              k.preventDefault();
              k.stopPropagation();
              if (!disabled && !c.pending(v)) link.click();
              return;
            }
          }
          final requestingController = c;
          if (requestingController.key(
            k.key,
            input: InputSource.actionInput(k),
            alt: k.altKey,
            fieldsetDisabled: fieldsetDisabled,
            stillFocused: () =>
                mounted &&
                !fieldsetDisabled &&
                requestingController == c &&
                hasTreeFocus(root),
            shift: k.shiftKey,
            modifier: k.ctrlKey || k.metaKey,
            event: k,
            rtl: web.window.getComputedStyle(root).direction == 'rtl',
            elapsed: clock.elapsed,
            labelForSearch: component.rowBuilder == null
                ? null
                : labelForSearch,
          )) {
            k.preventDefault();
            k.stopPropagation();
          }
        }),
      },
      [
        div(
          attributes: {'data-tree-row': ''},
          events: {
            'click': (e) {
              final row =
                  (e.currentTarget as web.Element).parentElement!
                      as web.HTMLElement;
              final target = e.target;
              if (target != null &&
                  target.isA<web.Element>() &&
                  (target as web.Element).closest('[role=treeitem]') != row) {
                return;
              }
              final active = activeElementInTree(row);
              final editing =
                  active != null &&
                  row.contains(active) &&
                  active.isA<web.HTMLElement>() &&
                  isTypingTarget(active as web.HTMLElement);
              void focusRow() {
                if (!editing) row.focus(web.FocusOptions(preventScroll: true));
              }

              if (disabled) {
                if (target != null &&
                    target.isA<web.Element>() &&
                    (target as web.Element).closest(labelLink) != null) {
                  e.preventDefault();
                }
                if (c.focusableWhenDisabled) {
                  c.focus(v);
                  focusRow();
                }
                return;
              }
              final k = e as web.MouseEvent;
              InputSource.run(
                e,
                () => c.press(
                  v,
                  input: InputSource.actionInput(e),
                  shift: k.shiftKey,
                  modifier: k.metaKey || k.ctrlKey,
                  requestFocus: focusRow,
                ),
              );
            },
          },
          [
            if (node.branch)
              span(
                attributes: {
                  'aria-hidden': 'true',
                  'data-indicator': '',
                  'data-slot': 'tree-indicator',
                  ...itemState,
                },
                events: {
                  'click': (e) {
                    e.stopPropagation();
                    if (disabled) return;
                    c.focus(v);
                    c.toggleBranch(v, recursive: (e as web.MouseEvent).altKey);
                    focus();
                  },
                },
                [.text(c.isExpanded(v) ? '▾' : '▸')],
              ),
            if (c.checkable)
              span(
                attributes: {
                  'aria-hidden': 'true',
                  'data-checkbox': '',
                  'data-slot': 'tree-checkbox',
                  checkAttribute: '',
                  if (disabled) 'data-disabled': '',
                },
                events: {
                  'click': (e) {
                    e.stopPropagation();
                    if (disabled) return;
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
            span(
              id: labelId,
              attributes: {'data-slot': 'tree-label', ...itemState},
              [component.rowBuilder?.call(node) ?? Component.text(node.label)],
            ),
          ],
        ),
        if (window == null && node.branch)
          DisclosurePanel(
            key: ValueKey(v),
            id: '${id(v)}:group',
            slot: 'tree-group',
            attributes: const {'role': 'group'},
            open: c.isExpanded(v),
            keepMounted:
                component.keepGroupMounted?.call(v) ?? component.keepMounted,
            hiddenUntilFound:
                component.findGroupInPage?.call(v) ??
                component.hiddenUntilFound,
            animateOnToggle: true,
            focusTrigger: () =>
                (web.document.getElementById(id(v)) as web.HTMLElement?)?.focus(
                  web.FocusOptions(preventScroll: true),
                ),
            onReveal: (_) => c.revealBranch(v, reason: TreeReason.findInPage),
            builder: () => Component.fragment([
              for (final (i, n) in node.children!.indexed)
                row(n, depth + 1, i + 1, node.children!.length),
            ]),
          ),
      ],
    );
  }

  Iterable<AgentItem>? renderedItems() {
    final root = kIsWeb ? observationRoot.currentNode : null;
    if (root == null) return null;
    final region = agentConfirm(root);
    final rows = root.querySelectorAll('[data-slot=tree-item]');
    final items = <AgentItem>[];
    for (var index = 0; index < rows.length; index++) {
      final row = rows.item(index) as web.HTMLElement;
      final value = row.getAttribute('data-value');
      if (value == null ||
          !c.containsItem(value) ||
          row.closest('[role=tree]') != root ||
          !visibleObservationChoice(row)) {
        continue;
      }
      var label = c.item(value).label;
      if (label.isEmpty || label == value) {
        final node =
            elementInTree(row, '${id(value)}:label') as web.HTMLElement?;
        if (node != null) label = nativeAccessibleName(node);
      }
      items.add(
        AgentItem(
          value,
          label,
          disabled: c.isDisabled(value) || disabledObservationChoice(row),
          confirm: agentChoiceConfirm(row, region) ?? c.item(value).confirm,
        ),
      );
    }
    return items;
  }

  @override
  Component build(BuildContext context) => ControllerView<List<String>>(
    controller: c,
    bindObservation: (binding, registry) {
      if (kIsWeb) {
        binding.readItemMarks = (values) =>
            readMarks(values, binding.surroundingConfirm?.call());
      }
      binding.bind(
        registry,
        c,
        component: 'tree',
        extraActions: c.observationActions,
        explainRefusal: c.agentRefusal,
        items: () => c.observationItems(disabledByAncestor: fieldsetDisabled),
        renderedItems: renderedItems,
        stepItems: c.observationChanges,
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
        locked: () => c.disabled || fieldsetDisabled,
        label: component.label,
        resolveLabel: () =>
            observationRootName(observationRoot.currentNode, component.label),
        resolveSections: () =>
            nativeObservationSections(observationRoot.currentNode),
      );
    },
    builder: () => div(
      key: observationRoot,
      id: component.id,
      attributes: {
        'role': 'tree',
        'data-slot': 'tree-root',
        if (c.disabled || fieldsetDisabled) ...{
          'aria-disabled': 'true',
          'data-disabled': '',
        },
        if (component.label.isNotEmpty) 'aria-label': component.label,
        if (component.labelledBy case final ids?) 'aria-labelledby': ids,
        if (c.mode == TreeMode.multiple) 'aria-multiselectable': 'true',
      },
      [
        marks.copies,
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
