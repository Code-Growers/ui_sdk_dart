import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'direct_drag.dart';

/// A two-dimensional slider. The child sizes the surface, and the thumb
/// follows the selected point from the surface's logical start and top.
class SdkArea extends StatefulWidget {
  const SdkArea({
    super.key,
    required this.controller,
    required this.label,
    required this.child,
    required this.thumb,
  });
  final AreaController controller;
  final String label;
  final Widget child, thumb;

  @override
  State<SdkArea> createState() => _AreaState();
}

class _AreaState extends State<SdkArea> {
  final surface = GlobalKey(), focus = FocusNode();
  AreaDrag? active;
  AreaController get c => widget.controller;
  bool get rtl => Directionality.of(context) == TextDirection.rtl;

  @override
  void initState() {
    super.initState();
    c.addListener(refresh);
  }

  void refresh() => setState(() {});
  @override
  void didUpdateWidget(SdkArea old) {
    super.didUpdateWidget(old);
    if (c != old.controller) {
      active?.detach();
      active = null;
      old.controller.removeListener(refresh);
      c.addListener(refresh);
    }
  }

  @override
  void deactivate() {
    active?.detach();
    active = null;
    super.deactivate();
  }

  @override
  void dispose() {
    c.removeListener(refresh);
    focus.dispose();
    super.dispose();
  }

  AreaValue point(Offset position) {
    final box = surface.currentContext!.findRenderObject()! as RenderBox;
    final local = box.globalToLocal(position);
    return c.pointAt(
      local.dx,
      local.dy,
      box.size.width,
      box.size.height,
      rtl: rtl,
    );
  }

  KeyEventResult key(FocusNode _, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final name =
        dragArrow(event.logicalKey) ??
        switch (event.logicalKey) {
          LogicalKeyboardKey.pageUp => 'PageUp',
          LogicalKeyboardKey.pageDown => 'PageDown',
          LogicalKeyboardKey.home => 'Home',
          LogicalKeyboardKey.end => 'End',
          _ => null,
        };
    final modifiers = dragModifiers;
    if (name != null &&
        c.key(
          name,
          shift: modifiers.shift,
          rtl: rtl,
          modified: modifiers.control || modifiers.alt || modifiers.meta,
          event: event,
        )) {
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    AreaValue stepped(int direction) => (
      x: c.x.snapToStep(c.value.x + direction * c.x.step),
      y: c.y.snapToStep(c.value.y),
    );
    final up = stepped(1), down = stepped(-1);
    final canIncrease = !c.disabled && up != c.value;
    final canDecrease = !c.disabled && down != c.value;
    return Semantics(
      container: true,
      slider: true,
      enabled: !c.disabled,
      focusable: !c.disabled,
      focused: focus.hasFocus,
      label: widget.label,
      value: c.description,
      increasedValue: canIncrease ? c.describe(up) : null,
      onIncrease: canIncrease ? () => c.key('ArrowRight') : null,
      decreasedValue: canDecrease ? c.describe(down) : null,
      onDecrease: canDecrease ? () => c.key('ArrowLeft') : null,
      child: Focus(
        focusNode: focus,
        includeSemantics: false,
        canRequestFocus: !c.disabled,
        onFocusChange: (_) => refresh(),
        onKeyEvent: key,
        child: DirectDragSurface(
          claimRelease: true,
          start: (event) {
            active = c.beginDrag(point(event.position), event: event);
            if (active?.active != true) return false;
            focus.requestFocus();
            return true;
          },
          move: (event) {
            if (active?.active != true) return false;
            active!.move(point(event.position), event: event);
            return true;
          },
          endWithEvent: (_, event) {
            final pending = active;
            active = null;
            pending?.end(event: event);
          },
          child: Stack(
            key: surface,
            clipBehavior: Clip.none,
            children: [
              widget.child,
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomSingleChildLayout(
                    delegate: _ThumbPosition(c.fractions, rtl),
                    child: widget.thumb,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ThumbPosition extends SingleChildLayoutDelegate {
  const _ThumbPosition(this.fractions, this.rtl);
  final AreaValue fractions;
  final bool rtl;
  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen();
  @override
  Offset getPositionForChild(Size size, Size childSize) => Offset(
    rtl
        ? size.width * (1 - fractions.x) - childSize.width
        : size.width * fractions.x,
    size.height * (1 - fractions.y),
  );
  @override
  bool shouldRelayout(_ThumbPosition old) =>
      old.fractions != fractions || old.rtl != rtl;
}
