import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/widgets.dart';

/// The scrolling list of a select popup, with optional scroll arrows.
class SelectScrollViewport extends StatefulWidget {
  const SelectScrollViewport({
    required this.open,
    required this.upArrow,
    required this.downArrow,
    required this.child,
  });

  final bool open;
  final Widget? upArrow, downArrow;
  final Widget child;

  @override
  State<SelectScrollViewport> createState() => _SelectScrollViewportState();
}

class _SelectScrollViewportState extends State<SelectScrollViewport>
    with SingleTickerProviderStateMixin {
  final scroll = ScrollController();
  late final ticker = createTicker(tick);
  bool up = false, down = false, updateScheduled = false;
  int direction = 0;
  Duration? previous;

  void stop() {
    ticker.stop();
    direction = 0;
    previous = null;
  }

  void tick(Duration elapsed) {
    if (!widget.open || !scroll.hasClients) {
      stop();
      return;
    }
    final pos = scroll.position;
    final ms = previous == null
        ? 16.0
        : (elapsed - previous!).inMicroseconds / 1000;
    previous = elapsed;
    final next = (pos.pixels + direction * .5 * ms).clamp(
      pos.minScrollExtent,
      pos.maxScrollExtent,
    );
    if (pos.pixels != next) scroll.jumpTo(next);
    if ((direction < 0 ? pos.extentBefore : pos.extentAfter) < 1) stop();
  }

  void updateAfterLayout() {
    if (updateScheduled) return;
    updateScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      updateScheduled = false;
      if (!mounted ||
          !scroll.hasClients ||
          !scroll.position.hasContentDimensions) {
        return;
      }
      final pos = scroll.position;
      final before = pos.extentBefore >= 1, after = pos.extentAfter >= 1;
      if (direction < 0 && !before || direction > 0 && !after) stop();
      if (before != up || after != down) {
        setState(() {
          up = before;
          down = after;
        });
      }
    });
  }

  @override
  void didUpdateWidget(SelectScrollViewport oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.open ||
        direction < 0 && widget.upArrow == null ||
        direction > 0 && widget.downArrow == null) {
      stop();
    }
  }

  Widget arrow(int by, Widget content) => Positioned(
    top: by < 0 ? 0 : null,
    bottom: by > 0 ? 0 : null,
    left: 0,
    right: 0,
    child: ExcludeSemantics(
      child: ExcludeFocus(
        child: MouseRegion(
          onEnter: (event) {
            if (event.kind == PointerDeviceKind.touch || direction == by) {
              return;
            }
            stop();
            direction = by;
            ticker.start();
          },
          onExit: (_) {
            if (direction == by) stop();
          },
          child: AbsorbPointer(child: content),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    updateAfterLayout();
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (event) {
        if (event.depth == 0) updateAfterLayout();
        return false;
      },
      child: Stack(
        children: [
          SingleChildScrollView(controller: scroll, child: widget.child),
          if (widget.open && up && widget.upArrow != null)
            arrow(-1, widget.upArrow!),
          if (widget.open && down && widget.downArrow != null)
            arrow(1, widget.downArrow!),
        ],
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    scroll.addListener(updateAfterLayout);
  }

  @override
  void dispose() {
    ticker.dispose();
    scroll.dispose();
    super.dispose();
  }
}
