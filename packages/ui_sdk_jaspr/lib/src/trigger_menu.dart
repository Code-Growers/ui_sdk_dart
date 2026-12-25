import 'input_event.dart' show isKeyEvent;
import 'client_render.dart';
import 'item_marks.dart';
import 'dom_observation.dart' show nativeObservationSections;
import 'popup_geometry.dart';
import 'portal.dart';
import 'disclosure_panel.dart';
import 'shortcuts.dart' show appleShortcuts, shortcutPress;
import 'primitive.dart' show PrimitiveScopeLookup;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/web.dart' as web;
import 'package:universal_web/js_interop.dart';

import 'controller_view.dart';
import 'dom_tree.dart';
import 'token_input.dart';

class SdkTriggerMenu extends StatefulComponent {
  const SdkTriggerMenu({
    super.key,
    required this.id,
    required this.label,
    required this.controller,
    this.observe = true,
    this.shortcut = 'ctrl+space',
    this.itemBuilder,
    this.arrow,
    this.keepMounted = false,
    this.pendingAnnouncement = 'Loading',
    this.container,
    this.onOpenChangeComplete,
    this.name,
    this.editorBuilder,
    this.editorMultiline = false,
    this.side = PopupSide.bottom,
    this.align = PopupAlign.start,
    this.gap = 4,
    this.alignOffset = 0,
    this.arrowPadding = 6,
    this.padding = 4,
    this.suggestionsLabel = 'Suggestions',
    this.emptyLabel = 'No suggestions',
    this.loadingLabel = 'Loading',
    this.errorLabel = 'Suggestions unavailable',
  });
  final String id, label, suggestionsLabel, loadingLabel, errorLabel;

  /// Shown when nothing matches, keeping the menu open. Null closes the menu
  /// when nothing matches instead.
  final String? emptyLabel;
  final String? name;
  final Component Function(Map<String, String> attributes)? editorBuilder;
  final bool editorMultiline, keepMounted;
  final String pendingAnnouncement;
  final Component Function(SelectOption, bool highlighted)? itemBuilder;
  final Component? arrow;
  final PopupSide side;
  final PopupAlign align;
  final double gap, alignOffset, padding, arrowPadding;
  final String? shortcut, container;
  final void Function(bool)? onOpenChangeComplete;

  /// Registers the menu for agent observation. A typed primitive that hosts
  /// the menu observes it instead.
  final bool observe;
  final TriggerMenuController controller;
  @override
  State<SdkTriggerMenu> createState() => _TriggerMenuState();

  /// The marks of the suggestions an agent chooses. One that completes a
  /// command's arguments runs that command, so it needs the command's too.
  Future<AgentItemMarks> readMarks(
    ItemMarks marks,
    Set<String> values,
    String? region,
  ) {
    ItemMarkup markup(SelectOption option) => (
      element: web.document.getElementById(
        '$id-suggestions-${Uri.encodeComponent(option.value)}',
      ),
      build: () => itemBuilder?.call(option, false),
    );
    return marks.read({
      for (final item in controller.items)
        if (values.contains(item.value))
          item.value: [
            markup(item),
            if (controller.command case final command?)
              (element: null, build: markup(command).build),
          ],
    }, region: region);
  }

  Component _build(
    GlobalNodeKey<web.HTMLElement> root,
    web.HTMLElement? Function() editorNode,
    ItemMarks marks,
  ) => ControllerView<bool>(
    controller: controller,
    bindObservation: observe
        ? (binding, registry) {
            if (kIsWeb) {
              binding.readItemMarks = (values) =>
                  readMarks(marks, values, binding.surroundingConfirm?.call());
            }
            controller.bindObservation(
              binding,
              registry,
              label: label,
              resolveSections: () =>
                  nativeObservationSections(root.currentNode),
              editorLocked: () =>
                  kIsWeb &&
                  editorNode()?.matches(
                        ':disabled, [readonly], [aria-readonly=true], [aria-disabled=true], [contenteditable=false]',
                      ) ==
                      true,
            );
          }
        : null,
    builder: () {
      final c = controller, listId = '$id-suggestions';
      final editor = editorBuilder;
      if (c.editorAdapter != null && editor == null) {
        throw StateError('An external text editor needs an editorBuilder.');
      }
      final singleLine = editor == null ? c.plainText : !editorMultiline;
      String optionId(String key) => '$listId-${Uri.encodeComponent(key)}';
      Component option(SelectOption item) {
        final highlighted = c.active == item.value;
        return div(
          id: optionId(item.value),
          attributes: {
            'role': 'option',
            'data-slot': 'trigger-menu-item',
            'aria-selected': highlighted.toString(),
            'aria-disabled': item.disabled.toString(),
          },
          events: {
            'mousedown': (e) => e.preventDefault(),
            'click': (_) => c.choose(item.value),
          },
          [itemBuilder?.call(item, highlighted) ?? Component.text(item.label)],
        );
      }

      final attributes = <String, String>{
        if (singleLine) 'role': 'combobox',
        'aria-autocomplete': 'list',
        'aria-haspopup': 'listbox',
        if (singleLine) 'aria-expanded': c.open.toString(),
        if (c.open) 'aria-controls': listId,
        if (c.open && c.navigated && c.active != null)
          'aria-activedescendant': optionId(c.active!),
      };
      return div(
        key: root,
        attributes: {
          'data-slot': 'trigger-menu-root',
          'style': 'position:relative',
        },
        events: {
          'keydown': (event) {
            // A keydown with no key, like the one autofill sends, isn't a key.
            if (!isKeyEvent(event)) return;
            final e = event as web.KeyboardEvent;
            if (shortcut case final binding?
                when !e.defaultPrevented &&
                    !e.isComposing &&
                    !e.repeat &&
                    matchesShortcut(
                      shortcutPress(e),
                      binding,
                      apple: appleShortcuts,
                    )) {
              if (c.openTrigger(reason: TriggerMenuReason.shortcut) != null) {
                e.preventDefault();
              }
              return;
            }
            if (!c.open || e.isComposing) return;
            // An editor's Ctrl or Cmd+Enter submit waits until the menu closes.
            if (e.key == 'Enter' &&
                (e.ctrlKey || e.metaKey) &&
                !e.shiftKey &&
                !e.altKey) {
              e.preventDefault();
              return;
            }
            if (e.metaKey || e.ctrlKey || e.altKey) return;
            switch (e.key) {
              case 'ArrowDown':
              case 'ArrowUp':
                e.preventDefault();
                c.move(e.key == 'ArrowDown' ? 1 : -1);
              case 'Escape':
                e.preventDefault();
                c.dismiss();
              case 'Enter':
              case 'Tab':
                if (!e.shiftKey && c.accept(tab: e.key == 'Tab')) {
                  e.preventDefault();
                }
            }
          },
          'focusout': (event) {
            final related = (event as web.FocusEvent).relatedTarget;
            if (related == null ||
                !(event.currentTarget as web.Element).contains(
                  related as web.Node,
                )) {
              c.dismiss(reason: TriggerMenuReason.focusOut);
            }
          },
        },
        [
          marks.copies,
          if (editor != null)
            editor({'id': id, 'aria-label': label, ...attributes})
          else if (c.plainText)
            _TriggerTextInput(
              id: id,
              name: name,
              label: label,
              controller: c,
              attributes: attributes,
            )
          else
            SdkTokenInput(
              id: id,
              name: name,
              label: label,
              controller: c.editor,
              attributes: attributes,
            ),
          _CaretPopup(
            editorId: id,
            editor: editorNode,
            caretRect: () {
              final selection = c.editorSelection;
              return selection == null
                  ? null
                  : c.editorAdapter?.rectAt?.call(selection.end);
            },
            container: container,
            open: c.open,
            onComplete: onOpenChangeComplete,
            onOutside: () => c.dismiss(reason: TriggerMenuReason.outside),
            onAnchorHidden: () =>
                c.dismiss(reason: TriggerMenuReason.anchorHidden),
            side: side,
            align: align,
            gap: gap,
            alignOffset: alignOffset,
            padding: padding,
            arrowPadding: arrowPadding,
            keepMounted: keepMounted,
            children: [
              div(
                id: listId,
                attributes: {
                  'role': 'listbox',
                  'aria-label': suggestionsLabel,
                  'aria-busy': c.loading.toString(),
                },
                [
                  for (final group in optionGroups(c.items))
                    if (group.label case final groupLabel?)
                      div(
                        attributes: {
                          'role': 'group',
                          'aria-label': groupLabel,
                          'data-slot': 'trigger-menu-group',
                        },
                        [
                          div(
                            attributes: {
                              'aria-hidden': 'true',
                              'data-slot': 'trigger-menu-group-label',
                            },
                            [.text(groupLabel)],
                          ),
                          ...group.options.map(option),
                        ],
                      )
                    else
                      ...group.options.map(option),
                ],
              ),
              if (c.hint case final hint?)
                span(
                  attributes: {'data-slot': 'trigger-menu-hint'},
                  [.text(hint)],
                ),
              if (c.loading ||
                  c.error != null ||
                  c.items.isEmpty && c.argument == null && emptyLabel != null)
                div(
                  attributes: {
                    'role': 'status',
                    'data-slot': c.loading || c.error != null
                        ? 'trigger-menu-status'
                        : 'trigger-menu-empty',
                  },
                  [
                    .text(
                      c.loading
                          ? loadingLabel
                          : c.error != null
                          ? errorLabel
                          : emptyLabel!,
                    ),
                  ],
                ),
              if (arrow case final decoration?)
                span(
                  attributes: {
                    'data-slot': 'trigger-menu-arrow',
                    'aria-hidden': 'true',
                    'style': 'position:absolute;pointer-events:none',
                  },
                  [decoration],
                ),
            ],
          ),
          div(
            attributes: {
              'role': 'status',
              'aria-atomic': 'true',
              'style': 'position:absolute;clip-path:inset(50%);width:1px;height:1px;overflow:hidden',
            },
            [if (c.announcePending) .text(pendingAnnouncement)],
          ),
        ],
      );
    },
  );
}

class _TriggerMenuState extends State<SdkTriggerMenu> {
  final root = GlobalNodeKey<web.HTMLElement>();
  final marks = ItemMarks();
  void Function()? unbindEmpty;

  // The built-in empty row is the menu's empty part while it has a label.
  void bindEmpty() {
    unbindEmpty?.call();
    unbindEmpty = component.emptyLabel == null
        ? null
        : component.controller.bindEmptyPart();
  }

  @override
  void initState() {
    super.initState();
    bindEmpty();
  }

  @override
  void didUpdateComponent(SdkTriggerMenu old) {
    super.didUpdateComponent(old);
    if (old.controller != component.controller ||
        (old.emptyLabel == null) != (component.emptyLabel == null)) {
      bindEmpty();
    }
  }

  @override
  void dispose() {
    unbindEmpty?.call();
    super.dispose();
  }

  web.HTMLElement? editorNode() {
    final wrapper = root.currentNode;
    if (wrapper == null) return null;
    final editor = elementInTree(wrapper, component.id) as web.HTMLElement?;
    return wrapper.contains(editor) ? editor : null;
  }

  @override
  Component build(BuildContext context) {
    // A typed primitive that hosts the menu reads the marks here too.
    final host = component.observe
        ? null
        : triggerMenuPrimitive.maybeOf(context);
    if (kIsWeb &&
        host != null &&
        identical(host.api.controller, component.controller)) {
      host.readItemMarks = (values) =>
          component.readMarks(marks, values, host.surroundingConfirm?.call());
    }
    return component._build(root, editorNode, marks);
  }
}

class _TriggerTextInput extends StatefulComponent {
  const _TriggerTextInput({
    required this.id,
    required this.name,
    required this.label,
    required this.controller,
    required this.attributes,
  });
  final String id, label;
  final String? name;
  final TriggerMenuController controller;
  final Map<String, String> attributes;
  @override
  State<_TriggerTextInput> createState() => _TextInputState();
}

class _TextInputState extends State<_TriggerTextInput> {
  final node = GlobalNodeKey<web.HTMLInputElement>();
  bool editing = false, composing = false;
  TriggerMenuController get c => component.controller;
  web.HTMLInputElement? get field => node.currentNode;
  void sync() {
    final el = kIsWeb ? field : null;
    if (el == null || editing || composing) return;
    if (el.value != c.editor.label) el.value = c.editor.label;
    if (hasTreeFocus(el) &&
        (el.selectionStart != c.editor.start ||
            el.selectionEnd != c.editor.end)) {
      el.setSelectionRange(c.editor.start, c.editor.end);
    }
  }

  void edit() {
    final el = field;
    if (el == null || composing) return;
    editing = true;
    try {
      c.editText(el.value, el.selectionStart ?? 0, el.selectionEnd ?? 0);
    } finally {
      editing = false;
    }
    sync();
  }

  @override
  void initState() {
    super.initState();
    if (rendersOnClient(context)) c.editor.addListener(sync);
  }

  @override
  void didUpdateComponent(_TriggerTextInput old) {
    super.didUpdateComponent(old);
    if (old.controller != c) {
      old.controller.editor.removeListener(sync);
      if (rendersOnClient(context)) c.editor.addListener(sync);
      sync();
    }
  }

  @override
  void dispose() {
    c.editor.removeListener(sync);
    super.dispose();
  }

  @override
  Component build(BuildContext context) => input(
    key: node,
    id: component.id,
    name: component.name,
    value: c.editor.label,
    type: InputType.text,
    attributes: {
      ...component.attributes,
      'aria-label': component.label,
      'autocomplete': 'off',
    },
    events: {
      for (final event in ['input', 'select', 'keyup', 'pointerup'])
        event: (_) => edit(),
      'compositionstart': (_) => composing = true,
      'compositionend': (_) {
        composing = false;
        edit();
      },
    },
  );
}

class _CaretPopup extends StatefulComponent {
  const _CaretPopup({
    required this.editorId,
    required this.editor,
    required this.caretRect,
    required this.open,
    required this.onOutside,
    required this.onAnchorHidden,
    this.container,
    this.onComplete,
    required this.side,
    required this.align,
    required this.gap,
    required this.alignOffset,
    required this.padding,
    required this.arrowPadding,
    required this.keepMounted,
    required this.children,
  });
  final String editorId;
  final web.HTMLElement? Function() editor;
  final AnchorBox? Function() caretRect;
  final String? container;
  final bool open;
  final void Function() onOutside, onAnchorHidden;
  final void Function(bool)? onComplete;
  final PopupSide side;
  final PopupAlign align;
  final double gap, alignOffset, padding, arrowPadding;
  final bool keepMounted;
  final List<Component> children;
  @override
  State<_CaretPopup> createState() => _CaretPopupState();
}

class _CaretPopupState extends State<_CaretPopup> {
  String get panelId => '${component.editorId}-suggestions-panel';
  web.HTMLElement? panelFor(web.HTMLElement? editor) =>
      ((editor == null ? null : elementInTree(editor, panelId)) ??
              (component.container == null
                  ? null
                  : web.document.getElementById(panelId)))
          as web.HTMLElement?;
  List<Component>? exiting;
  web.Document? watching;
  web.ResizeObserver? observer;
  late final anchorWatch = PopupAnchorWatch(
    position,
    () => component.onAnchorHidden(),
  );
  web.DOMRect? caret(web.HTMLElement editor) {
    final document = editor.ownerDocument;
    final window = document?.defaultView;
    if (document == null || window == null) return null;
    if (editor.tagName != 'INPUT') {
      final selection = window.getSelection();
      if (selection == null ||
          selection.rangeCount == 0 ||
          !editor.contains(selection.focusNode)) {
        return null;
      }
      final range = selection.getRangeAt(0).cloneRange()..collapse(false);
      final rect = range.getBoundingClientRect();
      return rect.height > 0 ? rect : null;
    }
    final field = editor as web.HTMLInputElement;
    final box = field.getBoundingClientRect(),
        css = window.getComputedStyle(field);
    final mirror = document.createElement('div') as web.HTMLElement;
    mirror.style.cssText =
        'position:fixed;visibility:hidden;pointer-events:none;white-space:pre;left:${box.left - field.scrollLeft}px;top:${box.top}px';
    for (final prop in [
      'font',
      'letter-spacing',
      'text-transform',
      'padding',
      'border',
      'direction',
      'text-align',
      'box-sizing',
      'width',
    ]) {
      mirror.style.setProperty(prop, css.getPropertyValue(prop));
    }
    final pos = field.selectionEnd ?? 0;
    mirror.appendChild(document.createTextNode(field.value.substring(0, pos)));
    final marker = document.createElement('span')..textContent = '​';
    mirror.appendChild(marker);
    mirror.appendChild(document.createTextNode(field.value.substring(pos)));
    document.body?.appendChild(mirror);
    try {
      return marker.getBoundingClientRect();
    } finally {
      mirror.remove();
    }
  }

  void position() {
    if (!mounted || !component.open) return;
    final editor = component.editor();
    final el = panelFor(editor);
    if (el == null || editor == null) return;
    final editorBounds = anchorWatch.read(editor);
    if (editorBounds == null) return;
    final customCaret = component.caretRect();
    final rect = customCaret == null ? caret(editor) : null;
    final anchor =
        customCaret ??
        (rect == null
            ? editorBounds
            : (
                x: rect.left,
                y: rect.top,
                width: rect.width,
                height: rect.height,
              ));
    final placement = positionPopup(
      el,
      anchor,
      side: component.side,
      align: component.align,
      gap: component.gap,
      alignOffset: component.alignOffset,
      padding: component.padding,
      rtl:
          editor.ownerDocument?.defaultView
              ?.getComputedStyle(editor)
              .direction ==
          'rtl',
    );
    applyPopupArrow(
      el,
      anchor: anchor,
      placement: placement,
      selector: '[data-slot=trigger-menu-arrow]',
      padding: component.arrowPadding,
      align: component.align,
    );
    if (observer == null) {
      observer = web.ResizeObserver((() => position()).toJS)..observe(el);
    }
  }

  late final update = ((web.Event _) => position()).toJS;
  late final outside = ((web.Event e) {
    final target = e.composedPath().toDart.firstOrNull;
    final editor = component.editor();
    if (target != null &&
        target.isA<web.Node>() &&
        editor?.contains(target as web.Node) != true &&
        panelFor(editor)?.contains(target as web.Node) != true) {
      component.onOutside();
    }
  }).toJS;
  void watch(bool value) {
    final next = value ? component.editor()?.ownerDocument : null;
    final previous = watching;
    if (next == previous) return;
    watching = next;
    if (previous != null) {
      observer?.disconnect();
      observer = null;
      anchorWatch.clear();
      previous.removeEventListener('pointerdown', outside, true.toJS);
      previous.removeEventListener('selectionchange', update);
      previous.removeEventListener('scroll', update, true.toJS);
      previous.defaultView?.removeEventListener('resize', update);
      watchPopupViewport(update, active: false, window: previous.defaultView);
    }
    if (next != null) {
      next.addEventListener('pointerdown', outside, true.toJS);
      next.addEventListener('selectionchange', update);
      next.addEventListener('scroll', update, true.toJS);
      next.defaultView?.addEventListener('resize', update);
      watchPopupViewport(update, active: true, window: next.defaultView);
    }
  }

  @override
  void initState() {
    super.initState();
    if (kIsWeb) watch(component.open);
  }

  @override
  void didUpdateComponent(_CaretPopup old) {
    super.didUpdateComponent(old);
    if (component.open != old.open) {
      exiting = component.open ? null : old.children;
      if (kIsWeb) watch(component.open);
    }
  }

  @override
  void dispose() {
    if (kIsWeb) watch(false);
    super.dispose();
  }

  @override
  Component build(BuildContext context) {
    if (kIsWeb && component.open) {
      context.binding.addPostFrameCallback(() {
        if (!mounted) return;
        watch(component.open);
        position();
      });
    }
    return SdkPortal(
      container: component.container,
      onMount: position,
      child: DisclosurePanel(
        id: panelId,
        slot: 'trigger-menu-content',
        open: component.open,
        keepMounted: component.keepMounted,
        hiddenUntilFound: false,
        attributes: {'style': 'position:fixed'},
        builder: () => Component.fragment(exiting ?? component.children),
        onComplete: (open) {
          if (!open) exiting = null;
          component.onComplete?.call(open);
        },
      ),
    );
  }
}
