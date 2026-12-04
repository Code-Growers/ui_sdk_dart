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
    if (key != null && key != c.focusedKey && c.keys.contains(key))
      c.focusKey(key);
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

  void observe() {
    final el = node.currentNode;
    if (!mounted || el == null) return;
    sizes ??= web.ResizeObserver(
      ((JSArray<web.ResizeObserverEntry> entries, web.ResizeObserver _) {
        if (!mounted) return;
        final measured = <String, double>{};
        for (final entry in entries.toDart) {
          final row = entry.target as web.HTMLElement;
          if (row == node.currentNode) {
            viewport();
            continue;
          }
          final key = row.getAttribute('data-virtual-key');
          if (key != null && observed.contains(row)) {
            final rect = row.getBoundingClientRect();
            measured[key] = component.horizontal ? rect.width : rect.height;
          }
        }
        c.measure(measured);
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

  @override
  void didUpdateComponent(SdkVirtualList old) {
    super.didUpdateComponent(old);
    if (old.controller != c || old.horizontal != component.horizontal) {
      sizes?.disconnect();
      observed.clear();
      old.controller.removeListener(refresh);
      if (rendersOnClient(context)) c.addListener(refresh);
    }
  }

  @override
  void dispose() {
    c.removeListener(refresh);
    sizes?.disconnect();
    super.dispose();
  }

  @override
  Component build(BuildContext context) {
    final w = component, axis = w.horizontal ? 'width' : 'height';
    final shown = c.items.map((i) => i.index).toSet();
    if (kIsWeb) context.binding.addPostFrameCallback(observe);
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
          if (target == null ||
              !target.isA<web.Node>() ||
              node.currentNode?.contains(target as web.Node) != true)
            c.focusKey(null);
        },
        'scroll': (_) => viewport(),
        'keydown': (_) => c.clearFound(),
        'pointerdown': (_) => c.clearFound(),
      },
      [
        div(
          attributes: {
            'data-virtual-space': '',
            'style': 'position:relative;$axis:${c.size + c.scrollMargin}px',
          },
          [
            for (final item in c.items)
              div(
                key: ValueKey(item.key),
                attributes: {
                  'role': w.itemRole,
                  if (w.itemRole != 'presentation')
                    'aria-posinset': '${item.index + 1}',
                  if (w.itemRole != 'presentation')
                    'aria-setsize': '${c.keys.length}',
                  'data-virtual-key': item.key,
                  if (item.found) 'data-found': '',
                  'style': w.horizontal
                      ? 'position:absolute;inset-inline-start:${item.start + c.scrollMargin}px;top:0;width:max-content'
                      : 'position:absolute;top:${item.start + c.scrollMargin}px;left:0;right:0',
                },
                [w.itemBuilder(item)],
              ),
            if (w.findable case final text?)
              for (var i = 0; i < c.keys.length; i++)
                if (!shown.contains(i))
                  div(
                    key: ValueKey(('find', c.keys[i])),
                    attributes: {
                      'hidden': 'until-found',
                      'aria-hidden': 'true',
                      'style': 'position:absolute',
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
                  ),
          ],
        ),
      ],
    );
  }
}
