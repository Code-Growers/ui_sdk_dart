import 'dart:async';

import 'controller_view.dart';

import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'dialog.dart';
import 'direct_drag.dart';
import 'drawer_body.dart';

export 'drawer_body.dart' show SdkDrawerNoDrag;

import 'package:flutter/gestures.dart' show PointerDeviceKind, PointerEvent;

import 'popup_layout.dart' show popupOverlayMedia;
import 'control.dart';

/// A panel that slides in from an edge and can snap to several sizes or be
/// swiped away.
class SdkDrawer<P, R> extends StatefulWidget {
  const SdkDrawer({
    super.key,
    required this.title,
    this.trigger,
    required this.controller,
    required this.content,
    this.payload,
    this.maxExtent,
    this.description,
    this.triggerShortcut,
    this.pendingAnnouncement = 'Loading',
    this.closeAction,
    this.closeValue,
    this.persistentContent,
    this.initialFocus,
    this.focusPanelOnOpen = false,
    this.returnFocus = true,
    this.finalFocus,

    this.onOpenChangeComplete,
    this.closeLabel = 'Close',
    this.handleLabel = 'Resize drawer',
    this.defaultParts = true,
    this.handle = true,
    this.observe = true,
  });
  final String title, closeLabel, handleLabel;

  /// The label of a built-in trigger. Without it, triggers are authored.
  final String? trigger;

  /// Renders the title, description and close button. Typed hosts author them.
  final bool defaultParts;

  /// Renders the draggable resize handle.
  final bool handle;

  /// Registers with the observation scope. Typed hosts register themselves.
  final bool observe;
  final String? description, triggerShortcut;
  final String pendingAnnouncement;
  final FutureOr<void> Function()? closeAction;
  final R? closeValue;
  final WidgetBuilder? persistentContent;
  final FocusNode? initialFocus, finalFocus;
  final bool focusPanelOnOpen;

  /// Whether the SDK restores focus after dismissal or removal.
  final bool returnFocus;
  final double? maxExtent;
  final void Function(bool)? onOpenChangeComplete;
  final P? payload;
  final DrawerController<P, R> controller;
  final Widget Function(P?) content;
  @override
  State<SdkDrawer<P, R>> createState() => _Drawer<P, R>();
}

class _Drawer<P, R> extends State<SdkDrawer<P, R>> {
  late bool modal;
  DrawerHandleDrag? handleDrag;

  void cancelHandle() {
    handleDrag?.finish(time: 0, cancelled: true);
    handleDrag = null;
  }

  void updateModal() {
    if (modal != c.isModal) setState(() => modal = c.isModal);
  }

  @override
  void initState() {
    super.initState();
    modal = c.isModal;
    c.addListener(updateModal);
  }

  @override
  void didUpdateWidget(SdkDrawer<P, R> old) {
    super.didUpdateWidget(old);
    if (old.controller != c) {
      old.controller.removeListener(updateModal);
      cancelHandle();
      c.addListener(updateModal);
      modal = c.isModal;
    }
  }

  @override
  void dispose() {
    c.removeListener(updateModal);
    cancelHandle();
    super.dispose();
  }

  final bodyKey = GlobalKey(), panelKey = GlobalKey();
  void measureBody() {
    if (!mounted ||
        !c.isOpen ||
        !c.points.any((p) => p.unit == DrawerSnapUnit.content)) {
      return;
    }
    final size = bodyKey.currentContext?.size;
    if (size != null) c.measureContent(c.vertical ? size.height : size.width);
  }

  DrawerController<P, R> get c => widget.controller;
  @override
  Widget build(BuildContext context) {
    // Before opening, resolve the initial snap and modality against the host
    // overlay. The mounted drawer measures its own route constraints below.
    final host = modal
        ? Navigator.maybeOf(context)?.overlay
        : Overlay.maybeOf(context);
    final media = popupOverlayMedia(context, host);
    final initialSize = c.vertical
        ? media.size.height - media.viewInsets.bottom
        : media.size.width;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final screen = c.isOpen ? c.viewport : initialSize;
      c.measure(screen, math.min(screen, widget.maxExtent ?? screen));
    });
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final align = switch (c.physical(rtl)) {
      DrawerSide.top => Alignment.topCenter,
      DrawerSide.left => Alignment.centerLeft,
      DrawerSide.right => Alignment.centerRight,
      _ => Alignment.bottomCenter,
    };
    return SdkDialog<P, R>(
      title: widget.title,
      description: widget.description,
      triggerShortcut: widget.triggerShortcut,
      pendingAnnouncement: widget.pendingAnnouncement,
      closeAction: widget.closeAction,
      closeValue: widget.closeValue,
      persistentContent: widget.persistentContent,
      initialFocus: widget.initialFocus,
      focusPanelOnOpen: widget.focusPanelOnOpen,
      returnFocus: widget.returnFocus,
      finalFocus: widget.finalFocus,

      modal: modal,
      trigger: widget.trigger,
      defaultParts: widget.defaultParts,
      observe: widget.observe,
      controller: c,
      content: (payload) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.handle)
            Focus(
              canRequestFocus: false,
              onKeyEvent: (_, event) {
                final key = {
                  LogicalKeyboardKey.arrowUp: 'ArrowUp',
                  LogicalKeyboardKey.arrowDown: 'ArrowDown',
                  LogicalKeyboardKey.arrowLeft: 'ArrowLeft',
                  LogicalKeyboardKey.arrowRight: 'ArrowRight',
                  LogicalKeyboardKey.home: 'Home',
                  LogicalKeyboardKey.end: 'End',
                }[event.logicalKey];
                return event is! KeyUpEvent &&
                        key != null &&
                        c.key(key, rtl: rtl)
                    ? KeyEventResult.handled
                    : KeyEventResult.ignored;
              },
              child: DirectDragSurface(
                escapeAfterThreshold: true,
                start: (event) {
                  final size = c.motion == null
                      ? null
                      : panelKey.currentContext?.size;
                  handleDrag = c.beginHandleDrag(
                    event.position.dx,
                    event.position.dy,
                    event.timeStamp.inMicroseconds / 1000,
                    visibleExtent: c.vertical ? size?.height : size?.width,
                    mouse: event.kind == PointerDeviceKind.mouse,
                    rtl: rtl,
                  );
                  return handleDrag != null;
                },
                move: (event) =>
                    handleDrag?.move(
                      event.position.dx,
                      event.position.dy,
                      event.timeStamp.inMicroseconds / 1000,
                    ) ??
                    false,
                endWithEvent: (cancelled, event) {
                  final handle = handleDrag;
                  handleDrag = null;
                  handle?.finish(
                    time: event is PointerEvent
                        ? event.timeStamp.inMicroseconds / 1000
                        : 0,
                    cancelled: cancelled,
                  );
                },
                child: SdkActionControl(
                  button: true,
                  activate: () =>
                      c.step(1, cycle: true, reason: DrawerSnapReason.handle),
                  child: Text(widget.handleLabel),
                ),
              ),
            ),
          widget.content(payload),
        ],
      ),
      payload: widget.payload,
      closeLabel: widget.closeLabel,
      onOpenChangeComplete: widget.onOpenChangeComplete,
      alignment: align,
      frame: (_, panel) => LayoutBuilder(
        builder: (context, bounds) {
          final screen = c.vertical ? bounds.maxHeight : bounds.maxWidth;
          final limit = math.min(screen, widget.maxExtent ?? screen);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted || !c.isOpen) return;
            c.measure(screen, limit);
            measureBody();
          });
          final motion = c.motion;
          final animated =
              motion != null &&
              motion.to == c.extent &&
              !c.dragging &&
              !MediaQuery.disableAnimationsOf(context);
          return AnimatedContainer(
            key: panelKey,
            duration: animated ? motion.duration : Duration.zero,
            curve: animated ? _DrawerCurve(motion) : Curves.linear,
            height: c.vertical ? c.extent : double.infinity,
            width: c.vertical ? double.infinity : c.extent,
            child: DrawerBodySurface(
              controller: c,
              visibleExtent: () {
                final size = panelKey.currentContext?.size;
                return c.vertical ? size?.height : size?.width;
              },
              child: SingleChildScrollView(
                scrollDirection: c.vertical ? Axis.vertical : Axis.horizontal,
                child: NotificationListener<SizeChangedLayoutNotification>(
                  onNotification: (_) {
                    WidgetsBinding.instance.addPostFrameCallback(
                      (_) => measureBody(),
                    );
                    return false;
                  },
                  child: SizeChangedLayoutNotifier(
                    child: KeyedSubtree(
                      key: bodyKey,
                      child: c.vertical
                          ? panel
                          : ConstrainedBox(
                              constraints: BoxConstraints(maxWidth: limit),
                              child: SingleChildScrollView(child: panel),
                            ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _DrawerCurve extends Curve {
  const _DrawerCurve(this.motion);
  final SpringMotion motion;
  @override
  double transformInternal(double t) => motion.progress(t);
}

/// Builds the presenting surface from the same extent used to lay out the drawer.
class SdkDrawerOutlet extends StatelessWidget {
  const SdkDrawerOutlet({
    super.key,
    required this.controller,
    required this.builder,
    required this.child,
  });
  final DrawerController controller;
  final Widget child;
  final Widget Function(BuildContext, DrawerOutletState, Widget) builder;
  @override
  Widget build(BuildContext context) => ControllerView(
    controller: controller,
    builder: () {
      final motion = controller.motion;
      final animate =
          motion != null &&
          controller.isOpen &&
          !controller.dragging &&
          !MediaQuery.disableAnimationsOf(context);
      return TweenAnimationBuilder<double>(
        tween: Tween<double>(end: controller.isOpen ? controller.extent : 0),
        duration: animate ? motion.duration : Duration.zero,
        curve: animate ? _DrawerCurve(motion) : Curves.linear,
        child: child,
        builder: (context, extent, child) =>
            builder(context, controller.outletAt(extent), child!),
      );
    },
  );
}
