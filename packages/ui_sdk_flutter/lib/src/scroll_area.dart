import 'package:flutter/widgets.dart';

import 'control.dart';

import 'package:ui_sdk_core/ui_sdk_core.dart';

/// A scrolling region with custom scrollbars.
class SdkScrollArea extends StatefulWidget {
  const SdkScrollArea({
    super.key,
    required this.label,
    required this.controller,
    required this.child,
    this.horizontal = false,
    this.vertical = true,
    this.height,
    this.endLabel,
  });
  final String label;
  final String? endLabel;
  final ScrollAreaController controller;
  final Widget child;
  final bool horizontal, vertical;
  final double? height;
  @override
  State<SdkScrollArea> createState() => _Area();
}

class _Area extends State<SdkScrollArea> {
  final x = ScrollController(), y = ScrollController();
  bool queued = false, scrolled = false;
  ScrollAreaController get model => widget.controller;
  void move(ScrollAreaAxis axis, double offset) {
    final controller = axis == ScrollAreaAxis.x ? x : y;
    if (controller.hasClients) controller.jumpTo(offset);
  }

  void animate(ScrollAreaAxis axis, double offset) {
    final controller = axis == ScrollAreaAxis.x ? x : y;
    if (!controller.hasClients) return;
    if (MediaQuery.maybeOf(context)?.disableAnimations == true) {
      move(axis, offset);
      return;
    }
    controller.animateTo(
      offset,
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOut,
    );
  }

  ScrollAreaMetrics metrics(ScrollController controller) {
    if (!controller.hasClients || !controller.position.hasContentDimensions) {
      return const ScrollAreaMetrics();
    }
    final position = controller.position;
    return ScrollAreaMetrics(
      offset: position.pixels,
      viewport: position.viewportDimension,
      content: position.maxScrollExtent + position.viewportDimension,
    );
  }

  void measure({bool moved = false}) {
    scrolled |= moved;
    if (queued) return;
    queued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      queued = false;
      if (!mounted) return;
      final moved = scrolled;
      scrolled = false;
      model.measure(metrics(x), metrics(y), scrolled: moved);
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void change() => setState(() {});
  void scroll() => measure(moved: true);
  void attach() {
    model.attach(move, animate: animate);
    model.addListener(change);
    measure();
  }

  @override
  void initState() {
    super.initState();
    x.addListener(scroll);
    y.addListener(scroll);
    attach();
  }

  @override
  void didUpdateWidget(SdkScrollArea old) {
    super.didUpdateWidget(old);
    if (old.controller != model) {
      old.controller.removeListener(change);
      old.controller.detach(move);
      attach();
    }
  }

  @override
  void dispose() {
    model.removeListener(change);
    model.detach(move);
    x.dispose();
    y.dispose();
    super.dispose();
  }

  Widget viewport(Widget child, ScrollAreaAxis axis) {
    final horizontal = axis == ScrollAreaAxis.x;
    return SingleChildScrollView(
      controller: horizontal ? x : y,
      scrollDirection: horizontal ? Axis.horizontal : Axis.vertical,
      child: child,
    );
  }

  Widget bar(Widget child, ScrollAreaAxis axis) {
    final horizontal = axis == ScrollAreaAxis.x;
    final controller = horizontal ? x : y;
    return RawScrollbar(
      controller: controller,
      thumbVisibility: model.visible(axis),
      scrollbarOrientation: horizontal ? ScrollbarOrientation.bottom : null,
      notificationPredicate: (event) {
        final source = event.context;
        return source != null &&
            controller.hasClients &&
            Scrollable.maybeOf(source)?.position == controller.position;
      },
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget child = widget.child;
    if (widget.horizontal) child = viewport(child, ScrollAreaAxis.x);
    if (widget.vertical) child = viewport(child, ScrollAreaAxis.y);
    if (widget.horizontal) child = bar(child, ScrollAreaAxis.x);
    if (widget.vertical) child = bar(child, ScrollAreaAxis.y);
    return MouseRegion(
      onEnter: (_) => model.hover(true),
      onExit: (_) => model.hover(false),
      child: Semantics(
        label: widget.label,
        container: true,
        child: SizedBox(
          height: widget.height,
          child: Stack(
            children: [
              NotificationListener<ScrollMetricsNotification>(
                onNotification: (_) {
                  measure();
                  return false;
                },
                child: ScrollConfiguration(
                  behavior: ScrollConfiguration.of(context)
                      .copyWith(scrollbars: false),
                  child: child,
                ),
              ),
              if (widget.endLabel case final label? when !model.atEnd)
                PositionedDirectional(
                  end: 8,
                  bottom: 8,
                  child: SdkActionControl(
                    button: true,
                    activate: model.scrollToEnd,
                    child: Text(label),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
