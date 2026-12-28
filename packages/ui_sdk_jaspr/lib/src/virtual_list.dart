import 'dart:async';

import 'client_render.dart';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

class SdkVirtualList extends StatefulComponent {
  const SdkVirtualList({
    super.key,
    required this.id,
    required this.label,
    required this.controller,
    required this.extent,
    required this.itemBuilder,
    this.horizontal = false,
    this.findable,
    this.role = 'list',
    this.itemRole = 'listitem',
  }) : assert(extent > 0);
  final String id, label, role, itemRole;
  final Virtualizer controller;
  final double extent;
  final bool horizontal;
  final String Function(int)? findable;
  final Component Function(VirtualItem) itemBuilder;
  @override
  State<SdkVirtualList> createState() => _VirtualListState();
}

class _VirtualListState extends State<SdkVirtualList> {
  final node = GlobalNodeKey<web.HTMLElement>();
  Virtualizer get c => component.controller;
  web.ResizeObserver? sizes;
  final observed = <web.HTMLElement>{};
  final pendingMeasurements = <web.HTMLElement>{};
  int? measurementFrame;
  web.Window? measurementView;
  bool get rtl =>
      component.horizontal && node.currentNode?.matches(':dir(rtl)') == true;
  int request = 0;
  void retainFocus() {
    if (!kIsWeb) return;
    final el = node.currentNode, active = web.document.activeElement;
    if (el == null || active == null || !el.contains(active)) return;
    final row = active.closest('[data-virtual-key]');
    if (row?.parentElement?.parentElement != el) return;
    final key = row?.getAttribute('data-virtual-key');
    if (key != null && key != c.focusedKey && c.keys.contains(key)) {
      c.focusKey(key);
    }
  }

  void refresh() {
    retainFocus();
    if (request != c.scrollRequest) {
      request = c.scrollRequest;
      final el = kIsWeb ? node.currentNode : null;
      if (el != null) {
        final target = c.offset, version = request, controller = c;
        final horizontal = component.horizontal;
        final position = horizontal && rtl ? -target : target;
        void apply() {
          if (horizontal) {
            el.scrollLeft = position;
          } else {
            el.scrollTop = position;
          }
        }

        apply();
        // A growing list can extend past the old scroll limit until it renders.
        if (((horizontal ? el.scrollLeft : el.scrollTop) - position).abs() >=
            1) {
          context.binding.addPostFrameCallback(() {
            if (mounted && c == controller && request == version) apply();
          });
        }
      }
    }
    setState(() {});
  }

  void viewport() {
    final el = node.currentNode;
    if (!mounted || el == null) return;
    c.setViewport(
      offset: component.horizontal
          ? el.scrollLeft * (rtl ? -1 : 1)
          : el.scrollTop,
      extent: (component.horizontal ? el.clientWidth : el.clientHeight)
          .toDouble(),
    );
  }

  // Input on the list ends a jump and a found mark. Read on the window, before
  // any handler, so a handler that starts a jump keeps it.
  static const jumpEnds = ['pointerdown', 'keydown'];
  web.Window? inputView;
  late final endJump = ((web.Event event) {
    final el = node.currentNode;
    if (el != null && event.composedPath().toDart.contains(el)) {
      c.clearFound();
    }
  }).toJS;
  void watchInput(web.Window? view) {
    if (view == inputView) return;
    for (final type in jumpEnds) {
      inputView?.removeEventListener(type, endJump, true.toJS);
      view?.addEventListener(
        type,
        endJump,
        web.AddEventListenerOptions(capture: true, passive: true),
      );
    }
    inputView = view;
  }

  void observe() {
    final el = node.currentNode;
    if (!mounted || el == null) return;
    watchInput(el.ownerDocument?.defaultView);
    sizes ??= web.ResizeObserver(
      ((JSArray<web.ResizeObserverEntry> entries, web.ResizeObserver _) {
        if (!mounted) return;
        pendingMeasurements.addAll(
          entries.toDart.map((entry) => entry.target as web.HTMLElement),
        );
        final view = node.currentNode?.ownerDocument?.defaultView;
        if (view == null || measurementFrame != null) return;
        measurementView = view;
        measurementFrame = view.requestAnimationFrame(
          ((num _) {
            measurementFrame = null;
            measurementView = null;
            if (!mounted) return;
            final rows = pendingMeasurements.intersection(observed);
            pendingMeasurements.clear();
            if (rows.remove(node.currentNode)) viewport();
            final measured = <String, double>{};
            for (final row in rows) {
              final key = row.getAttribute('data-virtual-key');
              if (key != null) {
                final rect = row.getBoundingClientRect();
                measured[key] = component.horizontal ? rect.width : rect.height;
              }
            }
            c.measure(measured);
          }).toJS,
        );
      }).toJS,
    );
    final children = el.querySelectorAll(
      ':scope > [data-virtual-space] > [data-virtual-key]',
    );
    final active = {
      el,
      for (var i = 0; i < children.length; i++)
        children.item(i) as web.HTMLElement,
    };
    for (final old in observed.difference(active)) {
      sizes!.unobserve(old);
    }
    for (final next in active.difference(observed)) {
      sizes!.observe(next);
    }
    observed
      ..clear()
      ..addAll(active);
    viewport();
  }

  @override
  void initState() {
    super.initState();
    if (rendersOnClient(context)) c.addListener(refresh);
  }

  void clearMeasurements() {
    if (measurementFrame case final frame?) {
      measurementView?.cancelAnimationFrame(frame);
    }
    measurementFrame = null;
    measurementView = null;
    pendingMeasurements.clear();
  }

  @override
  void didUpdateComponent(SdkVirtualList old) {
    super.didUpdateComponent(old);
    if (old.controller != c || old.horizontal != component.horizontal) {
      sizes?.disconnect();
      clearMeasurements();
      observed.clear();
      old.controller.removeListener(refresh);
      if (rendersOnClient(context)) c.addListener(refresh);
    }
  }

  @override
  void dispose() {
    c.removeListener(refresh);
    sizes?.disconnect();
    clearMeasurements();
    if (kIsWeb) watchInput(null);
    super.dispose();
  }

  /// Every index in row order, with its rendered item when it has one.
  Iterable<(int, VirtualItem?)> rowOrder() sync* {
    // A row kept for focus can sit outside the rendered range, or keep an
    // index another row now has, so every rendered row is placed by index
    // and none is left out.
    final rendered = <int, List<VirtualItem>>{};
    for (final item in c.items) {
      (rendered[item.index] ??= []).add(item);
    }
    for (var i = 0; i < c.keys.length; i++) {
      final rows = rendered.remove(i);
      if (rows == null) {
        yield (i, null);
      } else {
        for (final item in rows) {
          yield (i, item);
        }
      }
    }
    for (final rows in rendered.values) {
      for (final item in rows) {
        yield (item.index, item);
      }
    }
  }

  /// Where [item] sits across the scroller: in its lane, or all of it.
  String across(VirtualItem item) {
    final horizontal = component.horizontal, lanes = c.lanes;
    if (lanes == 1) return horizontal ? 'top:0' : 'left:0;right:0';
    final start = 'calc(${c.laneOf(item.index)} * 100% / $lanes)';
    return horizontal
        ? 'top:$start;height:calc(100% / $lanes)'
        : 'inset-inline-start:$start;width:calc(100% / $lanes)';
  }

  Component row(VirtualItem item) {
    final w = component;
    return div(
      key: ValueKey(item.key),
      attributes: {
        'role': w.itemRole,
        if (w.itemRole != 'presentation') 'aria-posinset': '${item.index + 1}',
        if (w.itemRole != 'presentation') 'aria-setsize': '${c.keys.length}',
        'data-virtual-key': item.key,
        if (item.found) 'data-found': '',
        'style': w.horizontal
            ? 'position:absolute;inset-inline-start:${item.start + c.scrollMargin}px;${across(item)};width:max-content'
            : 'position:absolute;top:${item.start + c.scrollMargin}px;${across(item)}',
      },
      [w.itemBuilder(item)],
    );
  }

  /// The hidden text of row [i] for find in page. [found] places it, shown
  /// but clear, over its rendered row.
  Component standIn(int i, String Function(int) text, VirtualItem? found) {
    final w = component;
    return div(
      key: ValueKey(('find', c.keys[i])),
      attributes: {
        if (found == null) 'hidden': 'until-found',
        'aria-hidden': 'true',
        if (found == null) 'data-findable': '' else 'data-findable-found': '',
        'style': found == null
            ? 'position:absolute'
            : w.horizontal
            ? 'position:absolute;opacity:0;pointer-events:none;inset-inline-start:${found.start + c.scrollMargin}px;${across(found)};width:${found.size}px'
            : 'position:absolute;opacity:0;pointer-events:none;top:${found.start + c.scrollMargin}px;height:${found.size}px;${across(found)}',
      },
      events: {
        'beforematch': (_) {
          retainFocus();
          final offset = c.reveal(i), el = node.currentNode;
          if (el == null) return;
          if (w.horizontal) {
            el.scrollLeft = rtl ? -offset : offset;
          } else {
            el.scrollTop = offset;
          }
        },
      },
      [.text(text(i))],
    );
  }

  @override
  Component build(BuildContext context) {
    final w = component, axis = w.horizontal ? 'width' : 'height';
    if (kIsWeb) {
      // Rows move between their stand-ins as the list reorders, and a moved
      // element loses focus. The row that had it takes it back.
      final el = node.currentNode, active = web.document.activeElement;
      final focused = el != null && active != null && el.contains(active)
          ? active as web.HTMLElement
          : null;
      context.binding.addPostFrameCallback(() {
        final now = web.document.activeElement;
        // Only focus the move lost, not focus that went somewhere on purpose.
        if (focused != null &&
            focused.isConnected &&
            (now == null || now == web.document.body)) {
          focused.focus(web.FocusOptions(preventScroll: true));
        }
        observe();
      });
    }
    return div(
      key: node,
      id: w.id,
      attributes: {
        'role': w.role,
        'aria-label': w.label,
        'style':
            'position:relative;overflow:auto;overflow-anchor:none;$axis:${w.extent}px',
      },
      events: {
        'focusin': (e) => c.focusKey(
          (e.target as web.Element?)
              ?.closest('[data-virtual-key]')
              ?.getAttribute('data-virtual-key'),
        ),
        'focusout': (e) {
          final target = (e as web.FocusEvent).relatedTarget;
          if (target == null) {
            // Focus going nowhere may be a row moving, which takes it back
            // once the list renders; see where it is afterwards.
            scheduleMicrotask(() {
              final active = web.document.activeElement, el = node.currentNode;
              if (active == null || el == null || !el.contains(active)) {
                c.focusKey(null);
              }
            });
          } else if (!target.isA<web.Node>() ||
              node.currentNode?.contains(target as web.Node) != true) {
            c.focusKey(null);
          }
        },
        'scroll': (_) => viewport(),
      },
      [
        div(
          attributes: {
            'data-virtual-space': '',
            // Lanes that lie across a sideways list share its height.
            'style':
                'position:relative;$axis:${c.size + c.scrollMargin}px'
                '${w.horizontal && c.lanes > 1 ? ";height:100%" : ""}',
          },
          [
            if (w.findable case final text?)
              // Stand-ins sit between the rows in row order, so find in page
              // steps through them in order. A found row keeps its stand-in,
              // clear and over the row, where the browser highlights the match.
              for (final (i, item) in rowOrder())
                if (item != null) ...[
                  row(item),
                  if (item.found && i < c.keys.length) standIn(i, text, item),
                ] else
                  standIn(i, text, null)
            else
              for (final item in c.items) row(item),
          ],
        ),
      ],
    );
  }
}
