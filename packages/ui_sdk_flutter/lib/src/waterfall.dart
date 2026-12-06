import 'primitive.dart' show SdkObservationScope;
import 'virtual_list.dart';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Rows of timed spans on a shared time axis, as in a request waterfall.
class SdkWaterfall extends StatefulWidget {
  const SdkWaterfall({
    super.key,
    required this.label,
    required this.controller,
    this.spanLabel = 'Span',
    this.timeLabel = 'Time',
    this.maxTicks = 6,
    this.viewportExtent,
    this.columns = const [],
    this.marks = const {},
    this.barColor = const Color(0xff227765),
  });
  final String label, spanLabel, timeLabel;
  final WaterfallController controller;
  final int maxTicks;
  final double? viewportExtent;
  final List<WaterfallColumn> columns;
  final Map<double, String> marks;
  final Color barColor;
  @override
  State<SdkWaterfall> createState() => _WaterfallState();
}

class _WaterfallState extends State<SdkWaterfall> {
  final focus = FocusNode(), clock = Stopwatch()..start();
  final observation = ValueObservationBinding<String?>();
  WaterfallController get c => widget.controller;
  final rows = <String, GlobalKey>{};
  WaterfallWindow? window;
  int request = 0;
  void refresh() {
    window?.sync(c);
    if (request != c.focusRequest) {
      request = c.focusRequest;
      focus.requestFocus();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final context = rows[c.active]?.currentContext;
        if (context != null) Scrollable.ensureVisible(context);
      });
    }
    setState(() {});
  }

  @override
  void initState() {
    super.initState();
    if (widget.viewportExtent != null) window = WaterfallWindow(c);
    request = c.focusRequest;
    c.addListener(refresh);
  }

  @override
  void didUpdateWidget(SdkWaterfall old) {
    super.didUpdateWidget(old);
    if (old.controller != c ||
        (old.viewportExtent == null) != (widget.viewportExtent == null)) {
      window?.dispose();
      window = widget.viewportExtent == null ? null : WaterfallWindow(c);
    }
    if (old.controller != c) {
      old.controller.removeListener(refresh);
      request = c.focusRequest;
      c.addListener(refresh);
      rows.clear();
    }
  }

  @override
  void dispose() {
    observation.dispose();
    c.removeListener(refresh);
    window?.dispose();
    focus.dispose();
    super.dispose();
  }

  KeyEventResult key(FocusNode _, KeyEvent e) {
    final kb = HardwareKeyboard.instance;
    if (e is KeyUpEvent || kb.isAltPressed) return KeyEventResult.ignored;
    final name =
        {
          LogicalKeyboardKey.home: 'Home',
          LogicalKeyboardKey.end: 'End',
          LogicalKeyboardKey.pageUp: 'PageUp',
          LogicalKeyboardKey.pageDown: 'PageDown',
          LogicalKeyboardKey.arrowLeft: 'ArrowLeft',
          LogicalKeyboardKey.arrowRight: 'ArrowRight',
          LogicalKeyboardKey.arrowUp: 'ArrowUp',
          LogicalKeyboardKey.arrowDown: 'ArrowDown',
          LogicalKeyboardKey.enter: 'Enter',
          LogicalKeyboardKey.space: ' ',
        }[e.logicalKey] ??
        e.character;
    final ctx = rows[c.active]?.currentContext,
        height = ctx?.size?.height,
        view = ctx == null ? null : Scrollable.maybeOf(ctx)?.position;
    final page =
        height != null &&
            height > 0 &&
            view != null &&
            view.hasViewportDimension
        ? (view.viewportDimension / height).floor() - 1
        : 10;
    return name != null &&
            c.key(
              name,
              rtl: Directionality.of(context) == TextDirection.rtl,
              modifier: kb.isControlPressed || kb.isMetaPressed,
              columns: 2 + widget.columns.length,
              pageSize: page.clamp(1, 100000),
              elapsed: clock.elapsed,
            )
        ? KeyEventResult.handled
        : KeyEventResult.ignored;
  }

  Widget track(double start, double size) => LayoutBuilder(
    builder: (_, bounds) => SizedBox(
      height: 22,
      child: Stack(
        children: [
          PositionedDirectional(
            start: bounds.maxWidth * start / 100,
            width: bounds.maxWidth * size / 100,
            top: 5,
            bottom: 5,
            child: ColoredBox(color: widget.barColor),
          ),
        ],
      ),
    ),
  );
  Widget row(WaterfallRow r) {
    final s = r.span,
        box = c.placement(s),
        active = focus.hasFocus && c.active == s.value;
    void select(int col) {
      c.focus(s.value, col);
      c.setValue(s.value, reason: TreeReason.itemPress);
    }

    void toggle() {
      c.focus(s.value);
      c.toggle(s.value);
    }

    Widget cell(int col, Widget child) => GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => select(col),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: active && c.column == col
              ? Border.all(color: widget.barColor)
              : null,
        ),
        child: child,
      ),
    );
    return Semantics(
      key: rows.putIfAbsent(s.value, GlobalKey.new),
      container: true,
      selected: c.selected == s.value,
      focused: active,
      expanded: s.children.isEmpty ? null : c.isExpanded(s.value),
      label: s.label,
      value: [
        c.barLabel(s),
        for (final col in widget.columns) '${col.label} ${col.text(s)}',
      ].join(', '),
      onTap: () => select(0),
      onExpand: s.children.isNotEmpty && !c.isExpanded(s.value) ? toggle : null,
      onCollapse: c.isExpanded(s.value) ? toggle : null,
      child: ExcludeSemantics(
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: active && c.column == 0
                ? Border.all(color: widget.barColor)
                : null,
          ),
          child: Row(
            children: [
              Expanded(
                child: cell(
                  1,
                  Padding(
                    padding: EdgeInsetsDirectional.only(
                      start: (r.level - 1) * 12.0,
                    ),
                    child: Row(
                      children: [
                        if (s.children.isNotEmpty)
                          GestureDetector(
                            onTap: toggle,
                            child: Padding(
                              padding: const EdgeInsets.all(4),
                              child: Text(c.isExpanded(s.value) ? '▾' : '▸'),
                            ),
                          ),
                        Flexible(child: Text(s.label)),
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(child: cell(2, track(box.start, box.size))),
              for (final (i, col) in widget.columns.indexed)
                Expanded(child: cell(i + 3, Text(col.text(s)))),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    c.bindObservation(
      observation,
      SdkObservationScope.of(context, placement: observation),
      label: widget.label,
    );
    final visible = c.rows;
    final ids = visible.map((r) => r.span.value).toSet();
    rows.removeWhere((key, _) => !ids.contains(key));
    return Focus(
      focusNode: focus,
      canRequestFocus: visible.isNotEmpty,
      onFocusChange: (_) => setState(() {}),
      onKeyEvent: key,
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        label: widget.label,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(child: Text(widget.spanLabel)),
                Expanded(
                  child: Semantics(
                    label: widget.timeLabel,
                    child: ExcludeSemantics(
                      child: LayoutBuilder(
                        builder: (_, b) => SizedBox(
                          height: 24,
                          child: Stack(
                            children: [
                              for (final mark in widget.marks.entries)
                                PositionedDirectional(
                                  start: b.maxWidth * c.percent(mark.key) / 100,
                                  child: Text(mark.value),
                                ),
                              for (final t in c.ticks(widget.maxTicks))
                                PositionedDirectional(
                                  start: b.maxWidth * t.position / 100,
                                  child: Text(t.label),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                for (final col in widget.columns)
                  Expanded(child: Text(col.label)),
              ],
            ),
            if (window case final view?)
              SdkVirtualList(
                label: widget.label,
                extent: widget.viewportExtent!,
                controller: view.layout,
                itemBuilder: (item) => row(view.visible[item.index]),
              )
            else
              for (final r in visible) row(r),
          ],
        ),
      ),
    );
  }
}
