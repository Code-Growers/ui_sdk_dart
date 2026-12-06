import 'input_event.dart' show isKeyEvent;

import 'client_render.dart';
import 'primitive.dart' show SdkObservationScope;
import 'virtual_list.dart';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/web.dart' as web;

class SdkWaterfall extends StatefulComponent {
  const SdkWaterfall({
    super.key,
    required this.id,
    required this.label,
    required this.controller,
    this.spanLabel = 'Span',
    this.timeLabel = 'Time',
    this.maxTicks = 6,
    this.viewportExtent,
    this.columns = const [],
    this.marks = const {},
  });
  final String id, label, spanLabel, timeLabel;
  final int maxTicks;
  final double? viewportExtent;
  final List<WaterfallColumn> columns;
  final Map<double, String> marks;
  final WaterfallController controller;
  @override
  State<SdkWaterfall> createState() => _WaterfallState();
}

class _WaterfallState extends State<SdkWaterfall> {
  final observation = ValueObservationBinding<String?>();
  WaterfallController get c => component.controller;
  WaterfallWindow? window;
  int request = 0;
  final clock = Stopwatch()..start();
  String id(String key, int col) =>
      '${component.id}-${Uri.encodeComponent(key)}-$col';
  void refresh() {
    window?.sync(c);
    setState(() {});
    if (request == c.focusRequest) return;
    request = c.focusRequest;
    if (kIsWeb) {
      context.binding.addPostFrameCallback(() {
        if (mounted && c.active != null) {
          (web.document.getElementById(
            id(c.active!, c.column),
          ) as web.HTMLElement?)?.focus();
        }
      });
    }
  }

  @override
  void initState() {
    super.initState();
    if (component.viewportExtent != null) window = WaterfallWindow(c);
    request = c.focusRequest;
    if (rendersOnClient(context)) c.addListener(refresh);
  }

  @override
  void didUpdateComponent(SdkWaterfall old) {
    super.didUpdateComponent(old);
    if (old.controller != c ||
        (old.viewportExtent == null) != (component.viewportExtent == null)) {
      window?.dispose();
      window = component.viewportExtent == null ? null : WaterfallWindow(c);
    }
    if (old.controller != c) {
      old.controller.removeListener(refresh);
      request = c.focusRequest;
      if (rendersOnClient(context)) c.addListener(refresh);
    }
  }

  @override
  void dispose() {
    observation.dispose();
    c.removeListener(refresh);
    window?.dispose();
    super.dispose();
  }

  Component row(WaterfallRow row) {
    final s = row.span,
        v = s.value,
        box = c.placement(s),
        open = c.isExpanded(v);
    Map<String, String> attrs(int col) => {
      'tabindex': c.active == v && c.column == col ? '0' : '-1',
      'data-column': '$col',
    };
    Map<String, EventCallback> events(int col) => {
      'focus': (_) => c.didFocus(v, col),
    };
    return div(
      id: id(v, 0),
      key: ValueKey(v),
      attributes: {
        ...attrs(0),
        'role': 'row',
        'data-slot': 'waterfall-row',
        'aria-level': '${row.level}',
        'aria-posinset': '${row.position}',
        'aria-setsize': '${row.siblings}',
        if (s.children.isNotEmpty) 'aria-expanded': '$open',
        if (c.selected == v) 'aria-selected': 'true',
        'style':
            '--waterfall-level:${row.level};--waterfall-start:${box.start}%;--waterfall-size:${box.size}%',
      },
      events: {
        ...events(0),
        'click': (_) {
          c.setValue(v, reason: TreeReason.itemPress);
        },
        'keydown': (event) {
          // A keydown with no key, like the one autofill sends, isn't a key.
          if (!isKeyEvent(event)) return;
          final e = event as web.KeyboardEvent,
              target = e.target as web.Element;
          if (e.defaultPrevented ||
              e.altKey ||
              e.isComposing ||
              target.getAttribute('data-column') == null) {
            return;
          }
          final el = e.currentTarget as web.HTMLElement;
          var scroll = el.parentElement;
          while (scroll != null && scroll.scrollHeight <= scroll.clientHeight) {
            scroll = scroll.parentElement;
          }
          final h = el.offsetHeight,
              size = h > 0 && scroll != null && scroll.clientHeight > h
                  ? (scroll.clientHeight / h).floor() - 1
                  : 10;
          if (c.key(
            e.key,
            rtl: web.window.getComputedStyle(el).direction == 'rtl',
            modifier: e.ctrlKey || e.metaKey,
            columns: 2 + component.columns.length,
            pageSize: size.clamp(1, 100000),
            elapsed: clock.elapsed,
          )) {
            e.preventDefault();
            e.stopPropagation();
          }
        },
      },
      [
        div(
          id: id(v, 1),
          attributes: {
            ...attrs(1),
            'role': 'rowheader',
            'data-slot': 'waterfall-row-header',
          },
          events: events(1),
          [
            if (s.children.isNotEmpty)
              span(
                attributes: {
                  'aria-hidden': 'true',
                  'data-slot': 'waterfall-indicator',
                },
                events: {
                  'click': (e) {
                    e.stopPropagation();
                    c.focus(v);
                    c.toggle(v);
                  },
                },
                [.text(open ? '▾' : '▸')],
              ),
            .text(s.label),
          ],
        ),
        div(
          id: id(v, 2),
          attributes: {
            ...attrs(2),
            'role': 'gridcell',
            'data-slot': 'waterfall-bar',
            'aria-label': c.barLabel(s),
          },
          events: events(2),
          [
            span(
              attributes: {
                'aria-hidden': 'true',
                'data-slot': 'waterfall-fill',
              },
              [],
            ),
          ],
        ),
        for (final (i, col) in component.columns.indexed)
          div(
            id: id(v, 3 + i),
            attributes: {
              ...attrs(3 + i),
              'data-slot': 'waterfall-cell',
              'data-column-id': col.id,
              'role': 'gridcell',
            },
            events: events(3 + i),
            [.text(col.text(s))],
          ),
      ],
    );
  }

  @override
  Component build(BuildContext context) {
    c.bindObservation(
      observation,
      SdkObservationScope.of(context, placement: observation),
      label: component.label,
    );
    return div(
      id: component.id,
      attributes: {
        'role': 'treegrid',
        'aria-label': component.label,
        'data-slot': 'waterfall-root',
        'aria-colcount': '${2 + component.columns.length}',
      },
      [
        div(
          attributes: {'role': 'row', 'data-slot': 'waterfall-header-row'},
          [
            div(
              attributes: {'role': 'columnheader'},
              [.text(component.spanLabel)],
            ),
            div(
              attributes: {
                'role': 'columnheader',
                'aria-label': component.timeLabel,
              },
              [
                div(
                  attributes: {
                    'aria-hidden': 'true',
                    'data-slot': 'waterfall-axis',
                  },
                  [
                    for (final mark in component.marks.entries)
                      span(
                        attributes: {
                          'data-slot': 'waterfall-mark',
                          'style': '--waterfall-mark:${c.percent(mark.key)}%',
                          'title': mark.value,
                        },
                        [.text(mark.value)],
                      ),
                    for (final tick in c.ticks(component.maxTicks))
                      span(
                        attributes: {
                          'data-slot': 'waterfall-tick',
                          'style': '--waterfall-tick:${tick.position}%',
                        },
                        [.text(tick.label)],
                      ),
                  ],
                ),
              ],
            ),
            for (final col in component.columns)
              div(
                attributes: {'role': 'columnheader', 'data-column-id': col.id},
                [.text(col.label)],
              ),
          ],
        ),
        if (window case final view?)
          SdkVirtualList(
            id: '${component.id}-viewport',
            label: component.label,
            role: 'rowgroup',
            itemRole: 'presentation',
            extent: component.viewportExtent!,
            controller: view.layout,
            findable: (index) => view.visible[index].span.label,
            itemBuilder: (item) => row(view.visible[item.index]),
          )
        else
          for (final entry in c.rows) row(entry),
      ],
    );
  }
}
