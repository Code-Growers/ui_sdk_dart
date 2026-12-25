import 'client_render.dart';
import 'primitive.dart';

import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/web.dart' as web;

class SdkPagination extends StatefulComponent {
  const SdkPagination({
    super.key,
    required this.controller,
    this.label = 'Pagination',
    this.getHref,
    this.disabled = false,
    this.siblings = 1,
    this.boundaries = 1,
    this.itemLabel = defaultPageLabel,
  });
  final PaginationController controller;
  final String label;
  final String Function(int)? getHref;
  final String Function(PageAction, int) itemLabel;
  final bool disabled;
  final int siblings, boundaries;
  @override
  State<SdkPagination> createState() => _PaginationState();
}

class _PaginationState extends State<SdkPagination> {
  final observation = ValueObservationBinding<int>();

  (PageAction, int)? held;
  Timer? release;
  void refresh() => setState(() {});
  @override
  void initState() {
    super.initState();
    if (rendersOnClient(context)) component.controller.addListener(refresh);
  }

  @override
  void didUpdateComponent(SdkPagination oldComponent) {
    super.didUpdateComponent(oldComponent);
    if (oldComponent.controller != component.controller) {
      oldComponent.controller.removeListener(refresh);
      if (rendersOnClient(context)) component.controller.addListener(refresh);
    }
  }

  @override
  void dispose() {
    observation.dispose();
    component.controller.removeListener(refresh);
    release?.cancel();
    super.dispose();
  }

  Component item(PageAction action, [int? number]) {
    final c = component.controller;
    final page = held?.$1 == action ? held!.$2 : number ?? c.target(action);
    final disabled =
        component.disabled ||
        (number == null && held?.$1 != action && page == c.page);
    final label = component.itemLabel(action, page);
    final attrs = {
      'aria-label': label,
      'data-slot': number == null
          ? 'pagination-${action.name}'
          : 'pagination-link',
      if (disabled) 'data-disabled': '',
      if (number == c.page) 'aria-current': 'page',
      if (disabled) 'aria-disabled': 'true',
    };
    final children = [Component.text(number?.toString() ?? label)];
    if (component.getHref case final href?) {
      return Component.element(
        tag: 'a',
        attributes: {
          ...attrs,
          if (disabled) ...{
            'tabindex': '-1',
            'role': 'link',
          } else
            'href': ?safeHref(href(page)),
        },
        events: {
          'click': (event) {
            final e = event as web.MouseEvent;
            if (disabled) {
              e.preventDefault();
              return;
            }
            if (e.defaultPrevented ||
                e.button != 0 ||
                e.metaKey ||
                e.ctrlKey ||
                e.shiftKey ||
                e.altKey) {
              return;
            }
            if (c.page == page) return;
            if (number == null) {
              held = (action, page);
              release?.cancel();
              release = Timer(Duration.zero, () {
                if (mounted) setState(() => held = null);
              });
            }
            if (!c.setPage(page, action: action)) e.preventDefault();
          },
        },
        children: children,
      );
    }
    return button(
      type: ButtonType.button,
      attributes: attrs,
      onClick: () {
        if (!disabled) c.setPage(page, action: action);
      },
      children,
    );
  }

  Component listItem(Object key, Component child) => li(
    key: ValueKey(key),
    attributes: {'data-slot': 'pagination-item'},
    [child],
  );

  @override
  Component build(BuildContext context) {
    final m = component.controller;
    observation.bind(
      SdkObservationScope.of(context, placement: observation),
      m,
      component: 'pagination',
      extraActions: m.observationActions,
      key: 'page',
      action: 'setPage',
      read: () => m.page,
      write: m.setPage,
      locked: () => component.disabled,
      label: component.label,
    );

    final c = component.controller;
    return nav(
      attributes: {
        'aria-label': component.label,
        'data-slot': 'pagination-root',
        if (component.disabled) 'data-disabled': '',
      },
      [
        ul(
          attributes: {'data-slot': 'pagination-list'},
          [
            listItem(PageAction.first, item(PageAction.first)),
            listItem(PageAction.previous, item(PageAction.previous)),
            for (final (index, n) in paginationRange(
              c.page,
              c.pageCount,
              siblings: component.siblings,
              boundaries: component.boundaries,
            ).indexed)
              listItem(
                n ?? 'gap-$index',
                n == null
                    ? span(
                        attributes: {
                          'aria-hidden': 'true',
                          'data-slot': 'pagination-ellipsis',
                        },
                        [.text('…')],
                      )
                    : item(PageAction.page, n),
              ),
            listItem(PageAction.next, item(PageAction.next)),
            listItem(PageAction.last, item(PageAction.last)),
          ],
        ),
      ],
    );
  }
}
