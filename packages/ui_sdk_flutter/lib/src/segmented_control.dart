import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'radio.dart';

/// A row of mutually exclusive options shown as connected buttons.
class SdkSegmentedControl<T extends Object> extends StatefulWidget {
  const SdkSegmentedControl({
    super.key,
    this.required = false,
    this.requiredMessage = "Choose an option.",
    required this.controller,
    required this.label,
    required this.itemBuilder,
    this.indicatorBuilder,
    this.itemLabel,
    this.vertical = false,
    this.followHover = false,
    this.indicatorDuration = const Duration(milliseconds: 150),
  });
  final SegmentedControlController<T> controller;
  final String label, requiredMessage;
  final bool required;
  final String Function(T)? itemLabel;
  final Widget Function(T, bool, bool) itemBuilder;
  final Widget Function(T)? indicatorBuilder;
  final bool vertical, followHover;
  final Duration indicatorDuration;
  @override
  State<SdkSegmentedControl<T>> createState() => _SegmentedState<T>();
}

class _SegmentedState<T extends Object> extends State<SdkSegmentedControl<T>> {
  T? hovered;
  final root = GlobalKey(), items = <T, GlobalKey>{};
  Rect? bounds;
  bool scheduled = false;

  void measure() {
    if (scheduled) return;
    scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      scheduled = false;
      if (!mounted) return;
      final value = hovered ?? widget.controller.value;
      final target =
          items[value]?.currentContext?.findRenderObject() as RenderBox?;
      final box = root.currentContext?.findRenderObject() as RenderBox?;
      final next =
          target != null && target.hasSize && box != null && box.hasSize
          ? MatrixUtils.transformRect(
              target.getTransformTo(box),
              Offset.zero & target.size,
            )
          : null;
      if (next != bounds) setState(() => bounds = next);
    });
  }

  void changed() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(changed);
  }

  @override
  void didUpdateWidget(SdkSegmentedControl<T> old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(changed);
      widget.controller.addListener(changed);
      items.removeWhere((key, _) => !widget.controller.items.contains(key));
    }
    if (!widget.followHover || old.controller != widget.controller) {
      hovered = null;
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(changed);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    measure();
    final value = hovered ?? widget.controller.value;
    return MouseRegion(
      onExit: (_) {
        if (hovered != null) setState(() => hovered = null);
      },
      child: NotificationListener<SizeChangedLayoutNotification>(
        onNotification: (_) {
          measure();
          return false;
        },
        child: Stack(
          key: root,
          children: [
            if (bounds case final box? when value != null)
              AnimatedPositioned.fromRect(
                rect: box,
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : widget.indicatorDuration,
                child: IgnorePointer(
                  child: ExcludeSemantics(
                    child:
                        widget.indicatorBuilder?.call(value) ??
                        const ColoredBox(color: Color(0x22777777)),
                  ),
                ),
              ),
            SdkRadioGroup(
              observationComponent: 'segmented-control',
              controller: widget.controller,
              label: widget.label,
              required: widget.required,
              requiredMessage: widget.requiredMessage,
              vertical: widget.vertical,
              itemLabel: widget.itemLabel,
              itemBuilder: (value, checked, focused) =>
                  SizeChangedLayoutNotifier(
                    child: MouseRegion(
                      key: items.putIfAbsent(value, GlobalKey.new),
                      onEnter: (_) {
                        if (widget.followHover &&
                            widget.controller.enabled(value)) {
                          setState(() => hovered = value);
                        }
                      },
                      child: widget.itemBuilder(value, checked, focused),
                    ),
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
