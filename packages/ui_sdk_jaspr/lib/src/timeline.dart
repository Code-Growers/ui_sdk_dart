import 'input_event.dart' show isKeyEvent;

import 'client_render.dart';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/web.dart' as web;

class SdkTimeline extends StatefulComponent {
  const SdkTimeline({
    super.key,
    required this.controller,
    required this.id,
    required this.label,
    this.descriptionBuilder,
    this.markerBuilder,
    this.connectorBuilder,
    this.timeBuilder,
    this.titleBuilder,
  });
  final TimelineController controller;
  final String id, label;
  final Component Function(TimelineItem)? descriptionBuilder,
      markerBuilder,
      connectorBuilder,
      timeBuilder,
      titleBuilder;
  @override
  State<SdkTimeline> createState() => _TimelineState();
}

class _TimelineState extends State<SdkTimeline> {
  TimelineController get c => component.controller;
  int request = 0;
  String id(String part, String value) =>
      '${component.id}-$part-${Uri.encodeComponent(value)}';
  void update() {
    setState(() {});
    if (c.focusRequest == request) return;
    request = c.focusRequest;
    if (kIsWeb) {
      context.binding.addPostFrameCallback(() {
        if (mounted && c.active != null) {
          (web.document.getElementById(
            id('item', c.active!),
          ) as web.HTMLElement?)?.focus();
        }
      });
    }
  }

  void listen() {
    request = c.focusRequest;
    if (rendersOnClient(context)) c.addListener(update);
  }

  @override
  void initState() {
    super.initState();
    listen();
  }

  @override
  void didUpdateComponent(SdkTimeline old) {
    super.didUpdateComponent(old);
    if (old.controller != c) {
      old.controller.removeListener(update);
      listen();
    }
  }

  @override
  void dispose() {
    c.removeListener(update);
    super.dispose();
  }

  Component item(TimelineItem event, int index) {
    final key = event.value,
        orientation = c.horizontal ? 'horizontal' : 'vertical',
        described = [
          if (event.time != null || component.timeBuilder != null)
            id('time', key),
          if (event.description != null || component.descriptionBuilder != null)
            id('description', key),
        ];
    Map<String, String> attrs(String slot) => {
      'data-slot': 'timeline-$slot',
      'data-orientation': orientation,
      if (event.status != null) 'data-${event.status!.name}': '',
    };
    return div(
      key: ValueKey(key),
      id: id('item', key),
      attributes: {
        ...attrs('item'),
        'role': c.feed ? 'article' : 'listitem',
        'tabindex': c.active == key ? '0' : '-1',
        'aria-labelledby': id('title', key),
        if (described.isNotEmpty) 'aria-describedby': described.join(' '),
        if (event.status == TimelineStatus.current) 'aria-current': 'step',
        if (index == 0) 'data-first': '',
        if (index == c.items.length - 1) 'data-last': '',
        if (c.feed) 'aria-posinset': '${index + 1}',
        if (c.feed) 'aria-setsize': '${c.items.length}',
        'style': '--timeline-index:$index',
      },
      events: {
        'focus': (_) => c.didFocus(key),
        'keydown': (e) {
          // A keydown with no key, like the one autofill sends, isn't a key.
          if (!isKeyEvent(e)) return;
          final k = e as web.KeyboardEvent;
          if (k.defaultPrevented || k.isComposing) return;
          if (c.key(
            key,
            k.key,
            insideControl: k.target != k.currentTarget,
            modified: k.altKey || k.metaKey || k.ctrlKey || k.shiftKey,
            rtl:
                web.window
                    .getComputedStyle(k.currentTarget as web.Element)
                    .direction ==
                'rtl',
          )) {
            k.preventDefault();
          }
        },
      },
      [
        span(
          attributes: {...attrs('marker'), 'aria-hidden': 'true'},
          [
            if (component.markerBuilder != null)
              component.markerBuilder!(event),
          ],
        ),
        span(
          attributes: {...attrs('connector'), 'aria-hidden': 'true'},
          [
            if (component.connectorBuilder != null)
              component.connectorBuilder!(event),
          ],
        ),
        if (event.time != null || component.timeBuilder != null)
          Component.element(
            tag: 'time',
            id: id('time', key),
            attributes: attrs('time'),
            children: [
              component.timeBuilder?.call(event) ?? Component.text(event.time!),
            ],
          ),
        div(id: id('title', key), attributes: attrs('title'), [
          component.titleBuilder?.call(event) ?? Component.text(event.title),
        ]),
        if (described.contains(id('description', key)))
          div(id: id('description', key), attributes: attrs('description'), [
            component.descriptionBuilder?.call(event) ??
                Component.text(event.description!),
          ]),
      ],
    );
  }

  @override
  Component build(BuildContext context) => div(
    id: component.id,
    attributes: {
      'role': c.feed ? 'feed' : 'list',
      'aria-label': component.label,
      'data-slot': 'timeline-root',
      'data-orientation': c.horizontal ? 'horizontal' : 'vertical',
      'style': '--timeline-count:${c.items.length}',
      if (c.feed && c.busy) 'aria-busy': 'true',
      if (c.feed && c.busy) 'data-busy': '',
    },
    [for (final (i, event) in c.items.indexed) item(event, i)],
  );
}
