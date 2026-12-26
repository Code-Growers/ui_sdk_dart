import 'persistent_overlay.dart';
import 'primitive.dart' show SdkObservationScope;
import 'disclosure_panel.dart';
import 'shortcuts.dart';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'control.dart';

/// Where toasts appear; it stacks them, pauses them on hover and lets them be
/// swiped away.
class SdkToastRegion extends StatefulWidget {
  const SdkToastRegion({
    super.key,
    required this.toaster,
    this.label = 'Notifications',
    this.closeLabel = 'Close',
    this.pendingAnnouncement = 'Loading',
    this.exitDuration = const Duration(milliseconds: 150),
    this.maxVisible = 3,
    this.side = ToastSide.bottom,
    this.align = ToastAlign.end,
    this.shortcut = LogicalKeyboardKey.f6,
    this.shortcutKeys,
    this.expanded = false,
    this.pauseOnHover = true,
    this.pauseOnWindowBlur = true,
    this.placed = false,
    this.onNavigate,
    this.progressBuilder,
  });
  final Toaster toaster;
  final String label, closeLabel;
  final String pendingAnnouncement;
  final Duration exitDuration;
  final int maxVisible;
  final bool pauseOnHover, pauseOnWindowBlur;
  final ToastSide side;
  final ToastAlign align;
  final bool expanded, placed;
  final LogicalKeyboardKey? shortcut;
  final String? shortcutKeys;
  final ValueChanged<String>? onNavigate;

  /// Builds a decorative countdown from the remaining fraction in [0, 1].
  final Widget Function(ToastEntry toast, double fraction)? progressBuilder;
  @override
  State<SdkToastRegion> createState() => _Region();
}

class _Region extends State<SdkToastRegion> with WidgetsBindingObserver {
  late ToastRegionController region;
  OverlayState? placedHost;
  OverlayEntry? placedEntry;
  void Function()? releasePlacement;
  Widget? placedContent;

  void syncPlacement(OverlayState? host) {
    if (!mounted || placedHost == host) return;
    releasePlacement?.call();
    placedHost = host;
    if (host == null) {
      placedEntry = null;
      releasePlacement = null;
      return;
    }
    placedEntry = OverlayEntry(
      maintainState: true,
      builder: (context) {
        final alignment = AlignmentDirectional(switch (widget.align) {
          ToastAlign.start => -1,
          ToastAlign.center => 0,
          ToastAlign.end => 1,
        }, widget.side == ToastSide.top ? -1 : 1);
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: Align(
              alignment: alignment,
              child: placedContent ?? const SizedBox.shrink(),
            ),
          ),
        );
      },
    );
    releasePlacement = PersistentOverlay.attach(
      host,
      placedEntry!,
      onTop: true,
    );
  }

  final observation = ValueObservationBinding<List<String>>();
  final scope = FocusScopeNode(), nodes = <String, FocusNode>{};
  FocusNode? previous;
  Set<String> previouslyRendered = {};
  String? swiping;
  Offset delta = Offset.zero;
  void finishSwipe(String id) {
    if (swiping != id) return;
    swiping = null;
    delta = Offset.zero;
    region.resume('swipe');
    setState(() {});
  }

  void listen() {
    region = ToastRegionController(
      widget.toaster,
      maxVisible: widget.maxVisible,
      pauseOnHover: widget.pauseOnHover,
      pauseOnWindowBlur: widget.pauseOnWindowBlur,
    );
    if (WidgetsBinding.instance.lifecycleState case final state?) {
      didChangeAppLifecycleState(state);
    }
    region.attach();
    region.addListener(refresh);
  }

  void focusFirst() {
    nodes[region.visible.firstOrNull?.id]?.requestFocus();
  }

  void restore() {
    if (previous?.context?.mounted == true) previous?.requestFocus();
    previous = null;
  }

  void refresh() {
    final ids = region.visible.map((t) => t.id).toSet();
    if (swiping != null && !ids.contains(swiping)) {
      swiping = null;
      delta = Offset.zero;
      region.resume('swipe');
    }
    if (nodes.entries.any((e) => !ids.contains(e.key) && e.value.hasFocus)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          if (region.visible.isEmpty) {
            restore();
          } else {
            focusFirst();
          }
        }
      });
    }
    setState(() {});
  }

  late final shortcutRegion = ToastShortcutRegion(
    keys: () =>
        widget.shortcutKeys ?? widget.shortcut?.keyLabel.replaceAll(' ', ''),
    newest: () => region.visible.firstOrNull?.order,
    focused: () => scope.hasFocus,
  );

  bool shortcut(KeyEvent e) {
    if (e is! KeyDownEvent ||
        !shortcutRegion.takes(shortcutPress(e), apple: appleShortcuts)) {
      return false;
    }
    if (scope.hasFocus) {
      restore();
    } else {
      previous = FocusManager.instance.primaryFocus;
      focusFirst();
    }
    return true;
  }

  @override
  void initState() {
    super.initState();
    listen();
    WidgetsBinding.instance.addObserver(this);
    shortcutRegion.attach();
    HardwareKeyboard.instance.addHandler(shortcut);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed ||
        state == AppLifecycleState.inactive) {
      if (state == AppLifecycleState.inactive) {
        region.pause('app');
      } else {
        region.resume('app');
      }
      region.resume('page');
    } else {
      region.pause('page');
    }
  }

  @override
  void didUpdateWidget(SdkToastRegion old) {
    super.didUpdateWidget(old);
    if (old.toaster != widget.toaster) {
      region.dispose();
      swiping = null;
      delta = Offset.zero;
      listen();
    } else {
      region.maxVisible = widget.maxVisible;
      region.updatePauses(
        hover: widget.pauseOnHover,
        windowBlur: widget.pauseOnWindowBlur,
      );
    }
  }

  @override
  void dispose() {
    releasePlacement?.call();
    observation.dispose();
    shortcutRegion.detach();
    HardwareKeyboard.instance.removeHandler(shortcut);
    WidgetsBinding.instance.removeObserver(this);
    region.dispose();
    scope.dispose();
    for (final n in nodes.values) {
      n.dispose();
    }
    super.dispose();
  }

  Widget item(ToastEntry t) {
    final w = widget, c = w.toaster, pending = c.pending(t.id);
    Widget action(ToastAction a, bool cancel) => SdkActionControl(
      label: a.label,
      button: true,
      activate: pending
          ? null
          : () {
              if (a.href != null) w.onNavigate?.call(a.href!);
              c.activate(t.id, cancel: cancel);
            },
      child: Text(a.label),
    );
    final progress = region.progress(t.id);
    final progressBuilder = w.progressBuilder;
    return EscapeOwner(
      key: ValueKey(t.id),
      takes: t.dismissible,
      child: Focus(
        focusNode: nodes.putIfAbsent(t.id, FocusNode.new),
        onKeyEvent: (_, e) {
          if (e is KeyDownEvent &&
              e.logicalKey == LogicalKeyboardKey.escape &&
              t.dismissible) {
            c.dismiss(t.id, reason: ToastDismissReason.escapeKey);
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: GestureDetector(
          onPanStart: t.dismissible
              ? (_) {
                  if (swiping != null) return;
                  swiping = t.id;
                  delta = Offset.zero;
                  region.pause('swipe');
                }
              : null,
          onPanUpdate: t.dismissible
              ? (e) {
                  if (swiping == t.id) setState(() => delta += e.delta);
                }
              : null,
          onPanCancel: t.dismissible ? () => finishSwipe(t.id) : null,
          onPanEnd: t.dismissible
              ? (e) {
                  if (swiping != t.id) return;
                  final traveled = delta;
                  finishSwipe(t.id);
                  final speed = e.velocity.pixelsPerSecond;
                  if (toastSwipeDismisses(
                    traveled.dx,
                    traveled.dy,
                    vx: speed.dx / 1000,
                    vy: speed.dy / 1000,
                    side: w.side,
                    align: w.align,
                    rtl: Directionality.of(context) == TextDirection.rtl,
                  )) {
                    c.dismiss(t.id, reason: ToastDismissReason.swipe);
                  }
                }
              : null,
          child: Transform.translate(
            offset: swiping == t.id ? delta : Offset.zero,
            child: Semantics(
              container: true,
              explicitChildNodes: true,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    key: ValueKey(t.version),
                    liveRegion: true,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(t.title),
                        if (t.description != null) Text(t.description!),
                      ],
                    ),
                  ),
                  if (progress != null && progressBuilder != null)
                    ExcludeSemantics(
                      child: IgnorePointer(
                        child: TweenAnimationBuilder<double>(
                          key: ValueKey(progress),
                          duration: progress.paused
                              ? Duration.zero
                              : progress.remaining,
                          tween: Tween(
                            begin: progress.fraction,
                            end: progress.paused ? progress.fraction : 0,
                          ),
                          builder: (_, fraction, _) =>
                              progressBuilder(t, fraction),
                        ),
                      ),
                    ),
                  Wrap(
                    children: [
                      if (t.action != null) action(t.action!, false),
                      if (t.cancel != null) action(t.cancel!, true),
                      if (t.dismissible && t.cancel == null)
                        SdkActionControl(
                          button: true,
                          label: w.closeLabel,
                          activate: () => c.dismiss(
                            t.id,
                            reason: ToastDismissReason.closePress,
                          ),
                          child: Text(w.closeLabel),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    region.bindObservation(
      observation,
      SdkObservationScope.of(context, placement: observation),
      label: widget.label,
    );
    final items = region.items, ids = items.map((r) => r.toast.id).toSet();
    final unseen = items
        .where((r) => r.leaving && !previouslyRendered.contains(r.toast.id))
        .toList();
    previouslyRendered = ids;
    if (unseen.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          for (final row in unseen) {
            region.finishExit(row.toast);
          }
        }
      });
    }
    nodes.removeWhere((id, node) {
      if (ids.contains(id)) return false;
      node.dispose();
      return true;
    });
    final host = widget.placed && items.isNotEmpty
        ? Overlay.maybeOf(context, rootOverlay: true)
        : null;
    if (host != placedHost || host != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        syncPlacement(host);
        placedEntry?.markNeedsBuild();
      });
    }
    if (items.isEmpty) {
      placedContent = null;
      return const SizedBox.shrink();
    }
    final content = FocusScope(
      node: scope,
      onFocusChange: (inside) {
        if (!mounted) return;
        if (inside) {
          region.pause('focus');
        } else {
          region.resume('focus');
        }
      },
      child: MouseRegion(
        onEnter: (_) => region.pause('hover'),
        onExit: (_) => region.resume('hover'),
        child: Semantics(
          container: true,
          label: widget.label,
          explicitChildNodes: true,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: switch (widget.align) {
              ToastAlign.start => CrossAxisAlignment.start,
              ToastAlign.center => CrossAxisAlignment.center,
              ToastAlign.end => CrossAxisAlignment.end,
            },
            children: [
              for (final r
                  in widget.side == ToastSide.bottom ? items.reversed : items)
                ClipRect(
                  key: ValueKey(r.toast.id),
                  clipBehavior: swiping == r.toast.id
                      ? Clip.none
                      : Clip.hardEdge,
                  child: AnimatedAlign(
                    duration: widget.exitDuration,
                    alignment: widget.side == ToastSide.bottom
                        ? Alignment.bottomCenter
                        : Alignment.topCenter,
                    widthFactor: host == null ? null : 1,
                    heightFactor:
                        widget.expanded ||
                            region.expanded ||
                            r.toast.id == items.first.toast.id
                        ? 1
                        : .15,
                    child: DisclosurePanel(
                      open: !r.leaving,
                      fixedCrossAxisSizeFactor: host == null ? null : 1,
                      keepMounted: false,
                      duration: widget.exitDuration,
                      builder: (_) => item(r.toast),
                      onComplete: (open) {
                        if (!open) region.finishExit(r.toast);
                      },
                    ),
                  ),
                ),
              if (region.announcePending)
                Semantics(
                  liveRegion: true,
                  child: Text(widget.pendingAnnouncement),
                ),
            ],
          ),
        ),
      ),
    );
    placedContent = host == null ? null : content;
    return host == null ? content : const SizedBox.shrink();
  }
}
