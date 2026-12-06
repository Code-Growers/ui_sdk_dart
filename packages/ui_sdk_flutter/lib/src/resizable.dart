import 'primitive.dart' show SdkObservationScope;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Panels separated by handles that resize them by drag or keyboard.
class SdkResizable extends StatefulWidget {
  const SdkResizable({
    super.key,
    required this.controller,
    required this.panelBuilder,
    this.label,
    this.handleLabel,
    this.handleId,
    this.handleSize = 8,
    this.handleColor = const Color(0xff849a92),
  });
  final ResizableController controller;
  final Widget Function(ResizablePanel) panelBuilder;
  final String? label;
  final String Function(int index)? handleLabel, handleId;
  final double handleSize;
  final Color handleColor;
  @override
  State<SdkResizable> createState() => _ResizableState();
}

class _ResizableState extends State<SdkResizable> {
  final observation = ValueObservationBinding<List<double>>();
  ResizableController get c => widget.controller;
  double origin = 0, extent = 0;
  void update() => setState(() {});
  @override
  void initState() {
    super.initState();
    c.addListener(update);
  }

  @override
  void didUpdateWidget(SdkResizable old) {
    super.didUpdateWidget(old);
    if (old.controller != c) {
      old.controller.removeListener(update);
      old.controller.end();
      extent = 0;
      c.addListener(update);
    }
  }

  @override
  void dispose() {
    observation.dispose();
    c.removeListener(update);
    c.end();
    super.dispose();
  }

  Widget handle(int i) {
    final enabled = !c.locked(i),
        rtl = Directionality.of(context) == TextDirection.rtl;
    void start(DragStartDetails d) {
      if (c.beginDrag(i)) {
        origin = c.vertical ? d.globalPosition.dy : d.globalPosition.dx;
      }
    }

    void move(DragUpdateDetails d) => c.drag(
      (c.vertical ? d.globalPosition.dy : d.globalPosition.dx) - origin,
      rtl: rtl,
    );
    void end(DragEndDetails _) => c.end();
    void adjust(bool increase) {
      c.key(
        i,
        c.vertical
            ? (increase ? 'ArrowDown' : 'ArrowUp')
            : (increase != rtl ? 'ArrowRight' : 'ArrowLeft'),
        rtl: rtl,
      );
      c.end();
    }

    return Semantics(
      identifier: widget.handleId?.call(i),
      container: true,
      label: widget.handleLabel?.call(i) ?? c.panels[i].id,
      value: '${c.layout[i].round()}%',
      increasedValue: enabled ? '${c.steppedSize(i, true).round()}%' : null,
      decreasedValue: enabled ? '${c.steppedSize(i, false).round()}%' : null,
      enabled: enabled,
      onIncrease: enabled ? () => adjust(true) : null,
      onDecrease: enabled ? () => adjust(false) : null,
      child: Focus(
        canRequestFocus: enabled,
        onFocusChange: (v) {
          if (!v && c.dragging == null) c.end();
        },
        onKeyEvent: (_, e) {
          final name = {
            LogicalKeyboardKey.arrowDown: 'ArrowDown',
            LogicalKeyboardKey.arrowUp: 'ArrowUp',
            LogicalKeyboardKey.arrowLeft: 'ArrowLeft',
            LogicalKeyboardKey.arrowRight: 'ArrowRight',
            LogicalKeyboardKey.home: 'Home',
            LogicalKeyboardKey.end: 'End',
            LogicalKeyboardKey.enter: 'Enter',
          }[e.logicalKey];
          if (name == null) return KeyEventResult.ignored;
          if (e is KeyUpEvent) {
            if (c.dragging == null) c.end();
            return KeyEventResult.ignored;
          }
          final kb = HardwareKeyboard.instance;
          return !kb.isAltPressed &&
                  !kb.isControlPressed &&
                  !kb.isMetaPressed &&
                  c.key(i, name, rtl: rtl, shift: kb.isShiftPressed)
              ? KeyEventResult.handled
              : KeyEventResult.ignored;
        },
        child: Builder(
          builder: (context) => MouseRegion(
            cursor: c.vertical
                ? SystemMouseCursors.resizeRow
                : SystemMouseCursors.resizeColumn,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: enabled
                  ? (_) => Focus.of(context).requestFocus()
                  : null,
              onDoubleTap: enabled ? () => c.toggle(i) : null,
              onHorizontalDragStart: enabled && !c.vertical ? start : null,
              onHorizontalDragUpdate: enabled && !c.vertical ? move : null,
              onHorizontalDragEnd: enabled && !c.vertical ? end : null,
              onHorizontalDragCancel: enabled && !c.vertical ? c.end : null,
              onVerticalDragStart: enabled && c.vertical ? start : null,
              onVerticalDragUpdate: enabled && c.vertical ? move : null,
              onVerticalDragEnd: enabled && c.vertical ? end : null,
              onVerticalDragCancel: enabled && c.vertical ? c.end : null,
              child: SizedBox(
                width: c.vertical ? double.infinity : widget.handleSize,
                height: c.vertical ? widget.handleSize : double.infinity,
                child: ColoredBox(
                  color: Focus.of(context).hasFocus
                      ? const Color(0xff19765e)
                      : widget.handleColor,
                ),
              ),
            ),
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
    return LayoutBuilder(
      builder: (context, bounds) {
        final next =
            (c.vertical ? bounds.maxHeight : bounds.maxWidth) -
            widget.handleSize * (c.panels.length - 1);
        if (next != extent && next.isFinite && next > 0) {
          extent = next;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) c.measure(extent);
          });
        }
        final sizes = c.layout;
        return Flex(
          direction: c.vertical ? Axis.vertical : Axis.horizontal,
          children: [
            for (final (i, p) in c.panels.indexed) ...[
              if (i > 0) handle(i - 1),
              SizedBox(
                key: ValueKey(p.id),
                width: c.vertical
                    ? null
                    : next.clamp(0.0, double.maxFinite) * sizes[i] / 100,
                height: c.vertical
                    ? next.clamp(0.0, double.maxFinite) * sizes[i] / 100
                    : null,
                child: Offstage(
                  offstage: sizes[i] <= 0,
                  child: ExcludeFocus(
                    excluding: sizes[i] <= 0,
                    child: ClipRect(child: widget.panelBuilder(p)),
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
