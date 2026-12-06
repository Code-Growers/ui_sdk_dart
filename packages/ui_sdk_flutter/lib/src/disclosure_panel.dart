import 'package:flutter/widgets.dart';

/// Animates a panel open and closed, keeping it mounted when asked.
class DisclosurePanel extends StatefulWidget {
  const DisclosurePanel({
    super.key,
    required this.open,
    required this.keepMounted,
    required this.duration,
    required this.builder,
    this.onComplete,
    this.focusTrigger,
    this.fixedCrossAxisSizeFactor,
  });
  final bool open, keepMounted;
  final Duration duration;
  final double? fixedCrossAxisSizeFactor;
  final WidgetBuilder builder;
  final ValueChanged<bool>? onComplete;
  final VoidCallback? focusTrigger;
  @override
  State<DisclosurePanel> createState() => _Panel();
}

class _Panel extends State<DisclosurePanel>
    with SingleTickerProviderStateMixin {
  late final animation = AnimationController(
    vsync: this,
    value: widget.open ? 1 : 0,
    duration: widget.duration,
  );
  final panelFocus = FocusNode();
  int revision = 0;

  @override
  void didUpdateWidget(DisclosurePanel old) {
    super.didUpdateWidget(old);
    animation.duration = widget.duration;
    if (old.open != widget.open) {
      if (!widget.open && panelFocus.hasFocus) widget.focusTrigger?.call();
      animate(++revision);
    }
  }

  Future<void> animate(int current) async {
    final open = widget.open;
    try {
      await (open ? animation.forward() : animation.reverse()).orCancel;
    } on TickerCanceled {
      return;
    }
    if (!mounted || revision != current) return;
    setState(() {});
    widget.onComplete?.call(open);
  }

  @override
  void dispose() {
    panelFocus.dispose();
    animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hidden = !widget.open && animation.isDismissed;
    if (hidden && !widget.keepMounted) return const SizedBox.shrink();
    return Offstage(
      offstage: hidden,
      child: SizeTransition(
        sizeFactor: animation,
        fixedCrossAxisSizeFactor: widget.fixedCrossAxisSizeFactor,
        child: TickerMode(
          enabled: !hidden,
          child: Focus(
            focusNode: panelFocus,
            canRequestFocus: false,
            includeSemantics: false,
            descendantsAreFocusable: widget.open,
            child: IgnorePointer(
              ignoring: !widget.open,
              child: ExcludeSemantics(
                excluding: !widget.open,
                child: widget.builder(context),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
