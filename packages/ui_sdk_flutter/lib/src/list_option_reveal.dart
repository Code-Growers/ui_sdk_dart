import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Reveals virtual focus inside the nearest list viewport after its row is laid out.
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
  void reveal() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !widget.active) return;
      final row = context.findRenderObject();
      final position = Scrollable.maybeOf(context)?.position;
      if (row == null || position == null || !position.hasContentDimensions)
        return;
      final viewport = RenderAbstractViewport.of(row);
      final start = viewport.getOffsetToReveal(row, 0).offset;
      position.ensureVisible(
        row,
        alignmentPolicy: position.pixels > start
            ? ScrollPositionAlignmentPolicy.keepVisibleAtStart
            : ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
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
  Widget build(BuildContext context) => widget.child;
}
