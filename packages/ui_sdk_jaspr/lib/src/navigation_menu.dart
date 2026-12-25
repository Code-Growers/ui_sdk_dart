import 'input_event.dart' show isKeyEvent;
import 'dom_observation.dart'
    show
        agentChoiceConfirm,
        agentConfirm,
        nativeObservationSections,
        visibleObservationChoice,
        disabledObservationChoice,
        nativeAccessibleName;
import 'client_render.dart';
import 'disclosure_panel.dart';
import 'portal.dart';
import 'popup_geometry.dart';
import 'popup_focus.dart';
import 'dom_tree.dart' show composedClosest, deepFocusedElement;
import 'primitive.dart' show SdkObservationScope;
import 'selection_indicator.dart';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

class SdkNavigationMenu extends StatefulComponent {
  const SdkNavigationMenu({
    super.key,
    required this.id,
    required this.label,
    required this.controller,
    this.observe = true,
    this.onOpenChangeComplete,
    this.container,
    this.side = PopupSide.bottom,
    this.align = PopupAlign.start,
    this.gap = 4,
    this.alignOffset = 0,
    this.collisionPadding = 4,
    this.keepPanelMounted,
    this.linkIcon,
    this.mirrorLinkIcon,
    this.sharedViewport = false,
    this.hiddenUntilFound = false,
    this.followHover = false,
    this.panelContent,
  });
  final String id, label;
  final String? container;
  final PopupSide side;
  final PopupAlign align;
  final double gap, alignOffset, collisionPadding;
  final bool sharedViewport, hiddenUntilFound, followHover;

  /// Registers the menu for agent observation. A typed primitive that hosts
  /// the menu observes it instead.
  final bool observe;
  final NavigationMenuController controller;
  final void Function(bool)? onOpenChangeComplete;
  final bool Function(String id)? keepPanelMounted, mirrorLinkIcon;
  final Component? Function(String id)? linkIcon;

  /// The author's own content in an item's panel, after its links, like a
  /// search field. Arrow, Home and End keys on its tab stops move focus
  /// through the panel as on a link; in a text field they move the caret.
  final Component? Function(String id)? panelContent;
  @override
  State<SdkNavigationMenu> createState() => _Navigation();
}

class _Navigation extends State<SdkNavigationMenu> {
  final observationRoot = GlobalNodeKey<web.HTMLElement>();
  NavigationMenuController get c => component.controller;
  final observation = ValueObservationBinding<String?>();
  int request = 0;
  String? observedValue;
  (String, bool)? settling;
  void settled(String id, bool open) {
    if (settling != (id, open) || (c.value != null) != open) return;
    settling = null;
    component.onOpenChangeComplete?.call(open);
  }

  String id(String key) => '${component.id}-${Uri.encodeComponent(key)}';
  web.HTMLElement? get root =>
      web.document.getElementById(component.id) as web.HTMLElement?;
  web.HTMLElement? get panel {
    final value = c.value;
    return value == null
        ? null
        : web.document.getElementById('${id(value)}-panel') as web.HTMLElement?;
  }

  bool owns(web.Node node) =>
      root?.contains(node) == true || panel?.contains(node) == true;

  void focusOut(web.Event event) {
    final target = (event as web.FocusEvent).relatedTarget;
    if (target != null && !owns(target as web.Node)) {
      c.setValue(null, reason: NavigationReason.focusOut);
    }
  }

  late final outside = ((web.Event event) {
    final target = event.target;
    if (c.value != null && target != null && !owns(target as web.Node)) {
      c.setValue(null, reason: NavigationReason.outside);
    }
  }).toJS;

  late final tab = ((web.KeyboardEvent event) {
    if (!isKeyEvent(event)) return;
    if (event.key != 'Tab' ||
        event.defaultPrevented ||
        event.isComposing ||
        // An input method's keydown, which some browsers send instead.
        event.keyCode == 229 ||
        event.altKey ||
        event.ctrlKey ||
        event.metaKey ||
        component.container == null && !component.sharedViewport) {
      return;
    }
    final value = c.value, shown = panel;
    if (value == null || shown == null || shown.hasAttribute('hidden')) return;
    final trigger = web.document.getElementById(id(value)) as web.HTMLElement?;
    if (trigger == null) return;
    final doc = shown.ownerDocument!;
    final active = deepFocusedElement(doc.activeElement);
    final inside = popupTabStops(shown, active: active);
    if (inside.isEmpty) return;
    final scope =
        composedClosest(trigger, ':modal') as web.HTMLElement? ?? doc.body!;
    final outside = popupTabStops(scope, active: active, skip: shown);
    final at = outside.indexOf(trigger);
    final after = at >= 0 && at + 1 < outside.length ? outside[at + 1] : null;
    final next = event.shiftKey
        ? active == inside.first
              ? trigger
              : active == after && after != null
              ? inside.last
              : null
        : active == trigger
        ? inside.first
        : active == inside.last
        ? after
        : null;
    if (next == null) return;
    event.preventDefault();
    next.focus();
  }).toJS;

  late final layout = ((web.Event _) => measureViewport()).toJS;
  void update() {
    final next = c.value, previous = observedValue;
    observedValue = next;
    if (next == null && previous != null) {
      settling = (previous, false);
    } else if (next != null && (previous == null || settling?.$2 == true)) {
      settling = (next, true);
    }
    setState(() {});
    if (request != c.focusRequest) {
      request = c.focusRequest;
      final key = c.focusTarget;
      if (kIsWeb && key != null) {
        context.binding.addPostFrameCallback(() {
          if (mounted) {
            (web.document.getElementById(id(key)) as web.HTMLElement?)?.focus();
          }
        });
      }
    }
  }

  @override
  void initState() {
    super.initState();
    request = c.focusRequest;
    observedValue = c.value;
    if (rendersOnClient(context)) c.addListener(update);
    if (kIsWeb) {
      web.document.addEventListener('pointerdown', outside);
      web.document.addEventListener('keydown', tab);
      web.document.addEventListener('scroll', layout, true.toJS);
      web.window.addEventListener('resize', layout);
      watchPopupViewport(layout, active: true);
    }
  }

  @override
  void didUpdateComponent(SdkNavigationMenu old) {
    super.didUpdateComponent(old);
    if (old.controller != c) {
      old.controller.removeListener(update);
      old.controller.cancelHover();
      request = c.focusRequest;
      observedValue = c.value;
      settling = null;
      if (rendersOnClient(context)) c.addListener(update);
    }
  }

  // Runs [run] once [event] has bubbled to the window, or after this task if
  // a handler stopped it. A click on a detached element runs it right away.
  final pendingPresses = <void Function()>{};
  void afterDispatch(web.HTMLElement el, web.Event event, void Function() run) {
    final view = el.ownerDocument?.defaultView;
    if (view == null || !el.isConnected) {
      run();
      return;
    }
    late final JSFunction finish;
    var timer = 0;
    void cancel() {
      view.removeEventListener(event.type, finish);
      view.clearTimeout(timer);
    }

    void done() {
      if (!pendingPresses.remove(cancel)) return;
      cancel();
      run();
    }

    finish = ((web.Event _) => done()).toJS;
    timer = view.setTimeout((() => done()).toJS, 0.toJS);
    view.addEventListener(
      event.type,
      finish,
      web.AddEventListenerOptions(once: true),
    );
    pendingPresses.add(cancel);
  }

  @override
  void dispose() {
    for (final cancel in pendingPresses.toList()) {
      cancel();
    }
    pendingPresses.clear();
    observation.dispose();
    resize?.disconnect();
    anchorWatch.clear();
    c.removeListener(update);
    c.cancelHover();
    if (kIsWeb) {
      web.document.removeEventListener('pointerdown', outside);
      web.document.removeEventListener('keydown', tab);
      web.document.removeEventListener('scroll', layout, true.toJS);
      web.window.removeEventListener('resize', layout);
      watchPopupViewport(layout, active: false);
    }
    super.dispose();
  }

  // Fields keep the keys that move their caret or value. The browser decides
  // what's editable, since contenteditable inherits.
  static const fields =
      'input:not([type="checkbox"], [type="button"], [type="submit"], '
      '[type="reset"], [type="image"]), textarea, select';

  /// Arrow, Home and End keys on the author's tab stops in a panel step
  /// through the panel's tab stops, as upstream's `panelKeydown`. Links keep
  /// their own handler, and a nested menu's panel its own keys.
  void panelKeydown(web.Event event) {
    if (!isKeyEvent(event) || event.defaultPrevented) return;
    final e = event as web.KeyboardEvent;
    if (e.shiftKey || e.metaKey || e.ctrlKey || e.altKey) return;
    final scope = e.currentTarget as web.HTMLElement;
    final target = e.target as web.HTMLElement;
    // A field in a shadow root retargets the event to its host, so the
    // path's first element is the field.
    final origin = target.shadowRoot != null
        ? e.composedPath().toDart.firstOrNull
        : target;
    final field = origin != null && origin.isA<web.HTMLElement>()
        ? origin as web.HTMLElement
        : target;
    if (field.isContentEditable || field.matches(fields)) return;
    if (target.closest('[data-slot="navigation-menu-link"]') != null) return;
    const slot = '[data-slot="navigation-menu-content"]';
    if (target.closest(slot) != scope.closest(slot)) return;
    final rtl = web.window.getComputedStyle(scope).direction == 'rtl';
    final key = e.key;
    final Object? step =
        key == 'ArrowDown' || key == (rtl ? 'ArrowLeft' : 'ArrowRight')
        ? 1
        : key == 'ArrowUp' || key == (rtl ? 'ArrowRight' : 'ArrowLeft')
        ? -1
        : key == 'Home'
        ? 'first'
        : key == 'End'
        ? 'last'
        : null;
    if (step == null) return;
    final stops = popupTabStops(scope);
    final index = stops.indexWhere(
      (stop) => stop == target || stop.contains(target),
    );
    if (index < 0) return;
    e.preventDefault();
    final next = switch (step) {
      'first' => 0,
      'last' => stops.length - 1,
      final int by => (index + by).clamp(0, stops.length - 1),
      _ => index,
    };
    stops[next].focus();
  }

  Map<String, void Function(web.Event)> events(String key) => {
    'keydown': (event) {
      // A keydown with no key, like the one autofill sends, isn't a key.
      if (!isKeyEvent(event)) return;
      final e = event as web.KeyboardEvent;
      if (e.shiftKey || e.metaKey || e.ctrlKey || e.altKey) return;
      if (c.key(
        key,
        e.key,
        rtl:
            web.window
                .getComputedStyle(e.currentTarget as web.Element)
                .direction ==
            'rtl',
        hidden: (item) {
          final el = web.document.getElementById(id(item));
          return el != null && el.getClientRects().length == 0;
        },
      )) {
        e.preventDefault();
        e.stopPropagation();
      }
    },
  };
  Component link(NavigationLink l) {
    final icon = component.linkIcon?.call(l.id);
    return Component.element(
      tag: 'a',
      id: id(l.id),
      attributes: {
        'href': ?safeHref(l.href),
        'data-slot': 'navigation-menu-link',
        if (l.current) 'aria-current': 'page',
        if (icon != null) 'data-has-icon': '',
      },
      events: {
        ...events(l.id),
        'click': (event) {
          final e = event as web.MouseEvent;
          final modified =
              e.ctrlKey || e.shiftKey || e.altKey || e.metaKey || e.button == 1;
          // A router's handler delegated to the document must find the link
          // still in its open panel, so the menu closes once the click has
          // reached every handler, or after this task if one stopped it.
          afterDispatch(
            e.currentTarget as web.HTMLElement,
            e,
            () => c.selectLink(l, modified: modified),
          );
        },
      },
      children: [
        if (icon != null)
          span(
            attributes: {
              'aria-hidden': 'true',
              'data-slot': 'navigation-menu-link-icon',
              if (component.mirrorLinkIcon?.call(l.id) == true)
                'data-mirror': '',
            },
            [icon],
          ),
        .text(l.label),
      ],
    );
  }

  web.ResizeObserver? resize;
  web.HTMLElement? measured;
  late final anchorWatch = PopupAnchorWatch(
    measureViewport,
    () => c.setValue(null, reason: NavigationReason.anchorHidden),
  );
  void measureViewport() {
    if (!mounted) return;
    final viewport = web.document.getElementById(
      '${component.id}-viewport',
    ) as web.HTMLElement?;
    final visible = panel, item = c.value;
    if (visible == null || item == null) {
      resize?.disconnect();
      measured = null;
      anchorWatch.clear();
      return;
    }
    final floating = component.container == null ? null : viewport ?? visible;
    if (floating == null) {
      anchorWatch.clear();
      if (viewport == null) {
        resize?.disconnect();
        measured = null;
        return;
      }
    }
    void measure() {
      if (viewport != null) {
        viewport.style
          ..setProperty('--viewport-width', '${visible.offsetWidth}px')
          ..setProperty('--viewport-height', '${visible.offsetHeight}px');
      }
      if (floating == null) return;
      final trigger = web.document.getElementById(id(item));
      final anchor = anchorWatch.read(trigger);
      if (anchor == null) return;
      final direction = web.window.getComputedStyle(trigger!).direction;
      if (floating.getAttribute('dir') != direction) {
        floating.setAttribute('dir', direction);
      }
      positionPopup(
        floating,
        anchor,
        side: component.side,
        align: component.align,
        gap: component.gap,
        alignOffset: component.alignOffset,
        padding: component.collisionPadding,
        rtl: direction == 'rtl',
      );
    }

    if (measured != visible) {
      resize?.disconnect();
      measured = visible;
      resize = web.ResizeObserver((() => measureViewport()).toJS)
        ..observe(visible);
    }
    measure();
  }

  Component content(NavigationItem i) => DisclosurePanel(
    key: ValueKey(i.id),
    id: '${id(i.id)}-panel',
    slot: 'navigation-menu-content',
    open: c.value == i.id,
    keepMounted: component.keepPanelMounted?.call(i.id) ?? false,
    onComplete: (open) => settled(i.id, open),
    hiddenUntilFound: component.hiddenUntilFound,
    attributes: {
      'aria-labelledby': id(i.id),
      'data-orientation': c.vertical ? 'vertical' : 'horizontal',
      if (component.container != null && !component.sharedViewport)
        'style': 'position:fixed',
      if (c.motion(i.id) case final motion?) 'data-motion': motion,
    },
    onReveal: (_) => c.setValue(i.id, reason: NavigationReason.findInPage),
    builder: () => div(
      events: {
        'pointerenter': (_) => c.cancelHover(),
        'pointerleave': (_) => c.leave(),
        'focusout': focusOut,
        'keydown': panelKeydown,
      },
      [
        if (i.links.isNotEmpty)
          ul([
            for (final l in i.links) li([link(l)]),
          ]),
        ?component.panelContent?.call(i.id),
        if (i.submenu case final child?)
          SdkNavigationMenu(
            id: '${id(i.id)}-nested',
            label: i.label,
            controller: child,
            hiddenUntilFound: component.hiddenUntilFound,
            linkIcon: component.linkIcon,
            mirrorLinkIcon: component.mirrorLinkIcon,
          ),
      ],
    ),
  );
  Iterable<AgentItem> observedPanels() sync* {
    final root = observationRoot.currentNode;
    if (root == null) return;
    final byId = {
      for (final item in c.items)
        if (item.href == null) id(item.id): item,
    };
    final nodes = root.querySelectorAll('[data-navigation-trigger]');
    for (var i = 0; i < nodes.length; i++) {
      final trigger = nodes.item(i) as web.HTMLElement;
      if (trigger.closest('[data-slot=navigation-menu-root]') != root ||
          !visibleObservationChoice(trigger)) {
        continue;
      }
      final item = byId.remove(trigger.id);
      if (item == null) continue;
      final label = nativeAccessibleName(trigger);
      yield AgentItem(
        item.id,
        label.isEmpty ? item.id : label,
        disabled: item.disabled || disabledObservationChoice(trigger),
        confirm: agentChoiceConfirm(
          trigger,
          agentConfirm(observationRoot.currentNode),
        ),
      );
    }
  }

  @override
  Component build(BuildContext context) {
    c.bindObservation(
      observation,
      component.observe
          ? SdkObservationScope.of(context, placement: observation)
          : null,
      label: component.label,
      choices: kIsWeb ? observedPanels : null,
      resolveSections: () =>
          nativeObservationSections(observationRoot.currentNode),
    );
    if (kIsWeb) context.binding.addPostFrameCallback(measureViewport);
    return nav(
      key: observationRoot,
      id: component.id,
      attributes: {
        'aria-label': component.label,
        'data-slot': 'navigation-menu-root',
        'data-orientation': c.vertical ? 'vertical' : 'horizontal',
      },
      events: {'pointerleave': (_) => c.leave(), 'focusout': focusOut},
      [
        if (component.mirrorLinkIcon != null)
          Component.element(
            tag: 'style',
            children: [
              .text(
                '@layer ui-sdk {:where([data-slot=navigation-menu-link-icon][data-mirror]) {display:inline-block} :where([data-slot=navigation-menu-link-icon][data-mirror]:dir(rtl)) {scale:-1 1}}',
              ),
            ],
          ),
        ul(
          attributes: {
            'data-slot': 'navigation-menu-list',
            'data-orientation': c.vertical ? 'vertical' : 'horizontal',
          },
          [
            for (final i in c.items)
              li(
                attributes: {'data-slot': 'navigation-menu-item'},
                [
                  if (i.href != null && !i.disabled)
                    link(
                      NavigationLink(
                        i.id,
                        i.label,
                        i.href!,
                        current: i.current,
                      ),
                    )
                  else
                    button(
                      id: id(i.id),
                      type: ButtonType.button,
                      disabled: i.disabled,
                      attributes: {
                        'data-navigation-trigger': '',
                        'data-slot': 'navigation-menu-trigger',
                        if (c.value == i.id) 'data-selected': '',
                        'aria-expanded': (c.value == i.id).toString(),
                        if (c.value == i.id)
                          'aria-controls': '${id(i.id)}-panel',
                      },
                      events: {
                        ...events(i.id),
                        'pointerenter': (event) {
                          if ((event as web.PointerEvent).pointerType !=
                              'touch') {
                            c.hover(i.id);
                          }
                        },
                        'pointerleave': (_) => c.leave(),
                      },
                      onClick: () => c.toggle(i.id),
                      [.text(i.label)],
                    ),
                  if (!component.sharedViewport && i.href == null)
                    SdkPortal(
                      container: component.container,
                      onMount: measureViewport,
                      child: content(i),
                    ),
                ],
              ),
          ],
        ),
        SelectionIndicator(
          id: '${component.id}-indicator',
          slot: 'navigation-menu-indicator',
          prefix: 'active-item',
          item: '[data-navigation-trigger]',
          selected: ':scope > ul > li > [data-selected]',
          // With no panel open, it marks the link to the current page, and
          // moves when another link becomes current.
          fallback: ':scope > ul > li > [data-slot=navigation-menu-link][aria-current=page]',
          vertical: c.vertical,
          followHover: component.followHover,
        ),
        if (component.sharedViewport)
          SdkPortal(
            container: component.container,
            onMount: measureViewport,
            child: div(
              id: '${component.id}-viewport',
              attributes: {
                'data-slot': 'navigation-menu-viewport',
                if (component.container != null) 'style': 'position:fixed',
                if (c.value != null) 'data-open': '' else 'data-closed': '',
              },
              [
                for (final item in c.items)
                  if (item.href == null) content(item),
              ],
            ),
          ),
      ],
    );
  }
}
