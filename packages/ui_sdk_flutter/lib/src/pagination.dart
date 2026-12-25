import 'primitive.dart';

import 'dart:ui' show SemanticsRole;

import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'control.dart';

/// Links or buttons for moving between pages of results.
class SdkPagination extends StatefulWidget {
  const SdkPagination({
    super.key,
    required this.controller,
    this.label = 'Pagination',
    this.disabled = false,
    this.siblings = 1,
    this.boundaries = 1,
    this.itemLabel = defaultPageLabel,
    this.itemBuilder,
    this.getHref,
    this.onNavigate,
  });
  final PaginationController controller;
  final String label;
  final Uri Function(int page)? getHref;
  final ValueChanged<Uri>? onNavigate;
  final String Function(PageAction, int) itemLabel;
  final Widget Function(
    PageAction action,
    int page,
    bool current,
    bool disabled,
  )?
  itemBuilder;
  final bool disabled;
  final int siblings, boundaries;
  @override
  State<SdkPagination> createState() => _PaginationState();
}

class _PaginationState extends State<SdkPagination> {
  final observation = ValueObservationBinding<int>();

  void refresh() => setState(() {});
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(refresh);
  }

  @override
  void didUpdateWidget(SdkPagination oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(refresh);
      widget.controller.addListener(refresh);
    }
  }

  @override
  void dispose() {
    observation.dispose();
    widget.controller.removeListener(refresh);
    super.dispose();
  }

  Widget item(PageAction action, [int? number]) {
    final c = widget.controller;
    final page = number ?? c.target(action);
    final disabled = widget.disabled || (number == null && page == c.page);
    final label = widget.itemLabel(action, page);
    final href = widget.getHref?.call(page);
    return SdkActionControl(
      key: ValueKey((action, number)),
      button: href == null,
      link: href != null,
      linkUrl: disabled ? null : semanticLinkUrl(href?.toString()),
      focusableWhenDisabled: href == null,
      label: label,
      selected: number == null ? null : number == c.page,
      activate: disabled
          ? null
          : () {
              if (page != c.page && !c.setPage(page, action: action)) return;
              if (href != null) widget.onNavigate?.call(href);
            },
      child: ExcludeSemantics(
        child:
            widget.itemBuilder?.call(
              action,
              page,
              number == c.page,
              disabled,
            ) ??
            Text(number?.toString() ?? label),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.controller;
    observation.bind(
      SdkObservationScope.of(context, placement: observation),
      m,
      component: 'pagination',
      extraActions: m.observationActions,
      key: 'page',
      action: 'setPage',
      read: () => m.page,
      write: m.setPage,
      locked: () => widget.disabled,
      label: widget.label,
    );

    final c = widget.controller;
    return Semantics(
      container: true,
      role: SemanticsRole.navigation,
      explicitChildNodes: true,
      label: widget.label,
      child: Wrap(
        children: [
          item(PageAction.first),
          item(PageAction.previous),
          for (final n in paginationRange(
            c.page,
            c.pageCount,
            siblings: widget.siblings,
            boundaries: widget.boundaries,
          ))
            if (n == null)
              const ExcludeSemantics(child: Text('…'))
            else
              item(PageAction.page, n),
          item(PageAction.next),
          item(PageAction.last),
        ],
      ),
    );
  }
}
