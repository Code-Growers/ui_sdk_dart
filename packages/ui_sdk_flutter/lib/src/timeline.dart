import 'dart:ui' show SemanticsRole;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// A list of events in order, with their states.
class SdkTimeline extends StatefulWidget {
  const SdkTimeline({
    super.key,
    required this.controller,
    required this.label,
    this.descriptionBuilder,
    this.busyLabel = "Loading",
    this.markerBuilder,
    this.connectorBuilder,
    this.timeBuilder,
    this.titleBuilder,
  });
  final TimelineController controller;
  final String label, busyLabel;
  final Widget Function(TimelineItem)? descriptionBuilder,
      markerBuilder,
      connectorBuilder,
      timeBuilder,
      titleBuilder;
  @override
  State<SdkTimeline> createState() => _TimelineState();
}

class _TimelineState extends State<SdkTimeline> {
  final nodes = <String, FocusNode>{};
  TimelineController get c => widget.controller;
  int request = 0;
  void update() {
    setState(() {});
    if (c.focusRequest == request) return;
    request = c.focusRequest;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final node = nodes[c.active];
      node?.requestFocus();
      if (node?.context case final context?) Scrollable.ensureVisible(context);
    });
  }

  void listen() {
    request = c.focusRequest;
    c.addListener(update);
  }

  @override
  void initState() {
    super.initState();
    listen();
  }

  @override
  void didUpdateWidget(SdkTimeline old) {
    super.didUpdateWidget(old);
    if (old.controller != c) {
      old.controller.removeListener(update);
      listen();
    }
  }

  @override
  void dispose() {
    c.removeListener(update);
    for (final node in nodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  Widget item(TimelineItem item) {
    final node = nodes.putIfAbsent(item.value, FocusNode.new);
    return Focus(
      key: ValueKey(item.value),
      focusNode: node,
      includeSemantics: false,
      skipTraversal: c.active != item.value,
      onFocusChange: (focused) {
        if (focused && mounted) c.didFocus(item.value);
      },
      onKeyEvent: (_, event) {
        if (event is KeyUpEvent) return KeyEventResult.ignored;
        final keyboard = HardwareKeyboard.instance;
        final key = {
          LogicalKeyboardKey.pageUp: 'PageUp',
          LogicalKeyboardKey.pageDown: 'PageDown',
          LogicalKeyboardKey.home: 'Home',
          LogicalKeyboardKey.end: 'End',
          LogicalKeyboardKey.arrowLeft: 'ArrowLeft',
          LogicalKeyboardKey.arrowRight: 'ArrowRight',
          LogicalKeyboardKey.arrowUp: 'ArrowUp',
          LogicalKeyboardKey.arrowDown: 'ArrowDown',
        }[event.logicalKey];
        if (key != null &&
            c.key(
              item.value,
              key,
              insideControl: !node.hasPrimaryFocus,
              rtl: Directionality.of(context) == TextDirection.rtl,
              modified:
                  keyboard.isShiftPressed ||
                  keyboard.isAltPressed ||
                  keyboard.isControlPressed ||
                  keyboard.isMetaPressed,
            )) {
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Semantics(
        container: true,
        role: SemanticsRole.listItem,
        focusable: true,
        focused: node.hasPrimaryFocus,
        onFocus: node.requestFocus,
        value: item.status?.name,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.markerBuilder != null)
              ExcludeSemantics(child: widget.markerBuilder!(item)),
            if (widget.connectorBuilder != null)
              ExcludeSemantics(child: widget.connectorBuilder!(item)),
            if (item.time != null || widget.timeBuilder != null)
              widget.timeBuilder?.call(item) ?? Text(item.time!),
            widget.titleBuilder?.call(item) ?? Text(item.title),
            if (widget.descriptionBuilder != null)
              widget.descriptionBuilder!(item)
            else if (item.description != null)
              Text(item.description!),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final keys = c.items.map((item) => item.value).toSet();
    nodes.removeWhere((key, node) {
      if (keys.contains(key)) return false;
      node.dispose();
      return true;
    });
    return Semantics(
      container: true,
      role: SemanticsRole.list,
      label: widget.label,
      liveRegion: c.feed && !c.busy,
      value: c.feed && c.busy ? widget.busyLabel : null,
      explicitChildNodes: true,
      child: Flex(
        direction: c.horizontal ? Axis.horizontal : Axis.vertical,
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [for (final event in c.items) item(event)],
      ),
    );
  }
}
