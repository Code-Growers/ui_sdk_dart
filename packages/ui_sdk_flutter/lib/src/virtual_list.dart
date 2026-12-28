import 'dart:ui' show SemanticsRole;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// A long list that builds only the rows on screen.
class SdkVirtualList extends StatefulWidget {
  const SdkVirtualList({
    super.key,
    required this.controller,
    required this.label,
    required this.extent,
    required this.itemBuilder,
    this.horizontal = false,
    this.childrenRole,
  }) : assert(extent > 0);
  final Virtualizer controller;
  final String label;
  final double extent;
  final bool horizontal;
  final SemanticsRole? childrenRole;
  final Widget Function(VirtualItem) itemBuilder;
  @override
  State<SdkVirtualList> createState() => _VirtualListState();
}

class _VirtualListState extends State<SdkVirtualList> {
  final scroll = ScrollController();
  final rows = <String, GlobalKey>{};
  Virtualizer get c => widget.controller;
  int request = 0;
  // Whether the scroller still has to go where the controller jumped.
  bool jumping = false;
  void viewport() {
    if (mounted && scroll.hasClients && scroll.position.hasViewportDimension) {
      c.setViewport(
        offset: jumping ? c.offset : scroll.offset,
        extent: scroll.position.viewportDimension,
      );
    }
  }

  void refresh() {
    if (request != c.scrollRequest) {
      request = c.scrollRequest;
      final target = c.offset, version = request, controller = c;
      jumping = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        // A later jump in the same frame goes to its own row.
        if (!mounted || c != controller || request != version) return;
        jumping = false;
        if (scroll.hasClients && scroll.offset != target) {
          scroll.jumpTo(target.clamp(0, scroll.position.maxScrollExtent));
        }
      });
    }
    setState(() {});
  }

  void measure() {
    if (!mounted) return;
    viewport();
    final sizes = <String, double>{};
    for (final entry in rows.entries) {
      final box = entry.value.currentContext?.findRenderObject() as RenderBox?;
      if (box?.hasSize == true) {
        sizes[entry.key] = widget.horizontal
            ? box!.size.width
            : box!.size.height;
      }
    }
    c.measure(sizes);
  }

  @override
  void initState() {
    super.initState();
    c.addListener(refresh);
    scroll.addListener(viewport);
    HardwareKeyboard.instance.addHandler(keyPressed);
  }

  // A key on a row ends a jump and a found mark. Heard before the row's own
  // handlers, so one that starts a jump keeps it.
  bool keyPressed(KeyEvent event) {
    if (event is! KeyUpEvent && c.focusedKey != null) c.clearFound();
    return false;
  }

  @override
  void didUpdateWidget(SdkVirtualList old) {
    super.didUpdateWidget(old);
    if (old.controller != c) {
      old.controller.removeListener(refresh);
      c.addListener(refresh);
      request = c.scrollRequest;
      jumping = false;
    }
  }

  @override
  void dispose() {
    c.removeListener(refresh);
    HardwareKeyboard.instance.removeHandler(keyPressed);
    scroll.dispose();
    super.dispose();
  }

  /// Puts [row] in its lane, a share of the space across the scroller.
  Widget inLane(VirtualItem row, Widget child) {
    if (c.lanes == 1) return child;
    final share = 1 / c.lanes;
    final at = c.laneOf(row.index) * 2 / (c.lanes - 1) - 1;
    return FractionallySizedBox(
      widthFactor: widget.horizontal ? null : share,
      heightFactor: widget.horizontal ? share : null,
      alignment: widget.horizontal
          ? AlignmentDirectional(-1, at)
          : AlignmentDirectional(at, -1),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) => measure());
    final visible = c.items.map((row) => row.key).toSet();
    rows.removeWhere((key, _) => !visible.contains(key));
    return Semantics(
      label: widget.label,
      container: true,
      explicitChildNodes: true,
      child: SizedBox(
        height: widget.horizontal ? null : widget.extent,
        width: widget.horizontal ? widget.extent : null,
        child: NotificationListener<SizeChangedLayoutNotification>(
          onNotification: (_) {
            WidgetsBinding.instance.addPostFrameCallback((_) => measure());
            return false;
          },
          child: Listener(
            onPointerDown: (_) => c.clearFound(),
            child: SingleChildScrollView(
              controller: scroll,
              scrollDirection: widget.horizontal
                  ? Axis.horizontal
                  : Axis.vertical,
              child: SizedBox(
                width: widget.horizontal ? c.size + c.scrollMargin : null,
                height: widget.horizontal ? null : c.size + c.scrollMargin,
                child: Semantics(
                  container: widget.childrenRole != null,
                  role: widget.childrenRole,
                  child: Stack(
                    children: [
                      for (final row in c.items)
                        PositionedDirectional(
                          key: ValueKey(row.key),
                          start: widget.horizontal
                              ? row.start + c.scrollMargin
                              : 0,
                          end: widget.horizontal ? null : 0,
                          top: widget.horizontal
                              ? 0
                              : row.start + c.scrollMargin,
                          bottom: widget.horizontal && c.lanes > 1 ? 0 : null,
                          child: SizeChangedLayoutNotifier(
                            child: Focus(
                              canRequestFocus: false,
                              skipTraversal: true,
                              onFocusChange: (focus) {
                                if (focus) {
                                  c.focusKey(row.key);
                                } else if (c.focusedKey == row.key) {
                                  c.focusKey(null);
                                }
                              },
                              child: inLane(
                                row,
                                IndexedSemantics(
                                  index: row.index,
                                  key: rows.putIfAbsent(row.key, GlobalKey.new),
                                  child: widget.itemBuilder(row),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
