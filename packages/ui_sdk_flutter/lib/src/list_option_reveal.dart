import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Scrolls only the row's own viewport and preserves the surrounding page position.
void revealListOption(BuildContext context) {
  final row = context.findRenderObject();
  final position = Scrollable.maybeOf(context)?.position;
  if (row == null || position == null || !position.hasContentDimensions) return;
  final viewport = RenderAbstractViewport.of(row);
  final start = viewport.getOffsetToReveal(row, 0).offset;
  final end = viewport.getOffsetToReveal(row, 1).offset;
  final pixels = position.pixels;
  final target = pixels > start
      ? start
      : pixels < end
      ? end
      : pixels;
  final offset = target.clamp(
    position.minScrollExtent,
    position.maxScrollExtent,
  );
  if (offset != pixels) position.jumpTo(offset);
}

/// Reveals virtual focus inside the nearest list viewport after its row is laid out.
///
/// A row the pointer highlights stays where it is, so a list never scrolls
/// under the pointer.
class ListOptionReveal extends StatefulWidget {
  const ListOptionReveal({
    super.key,
    required this.active,
    required this.child,
  });

  final bool active;
  final Widget child;

  @override
  State<ListOptionReveal> createState() => _ListOptionRevealState();
}

class _ListOptionRevealState extends State<ListOptionReveal> {
  bool _pointed = false;

  // The highlight a hover causes rebuilds the row before the frame ends.
  void _hovered(PointerHoverEvent _) {
    _pointed = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _pointed = false);
  }

  void reveal() {
    if (_pointed) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !widget.active) return;
      revealListOption(context);
    });
  }

  @override
  void initState() {
    super.initState();
    if (widget.active) reveal();
  }

  @override
  void didUpdateWidget(ListOptionReveal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) reveal();
  }

  @override
  Widget build(BuildContext context) =>
      Listener(onPointerHover: _hovered, child: widget.child);
}
