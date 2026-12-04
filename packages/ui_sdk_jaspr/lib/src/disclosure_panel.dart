import 'dart:async';

import 'part_styles.dart';
import 'findable.dart';
import 'presence.dart';

export 'presence.dart' show waitForElementMotion, waitForExitMotion;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart' show PanelOpening;
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

/// Keeps a closing disclosure mounted until its CSS motion and child animations finish.
class DisclosurePanel extends StatefulComponent {
  const DisclosurePanel({
    super.key,
    required this.id,
    required this.slot,
    required this.open,
    required this.keepMounted,
    required this.hiddenUntilFound,
    required this.builder,
    this.attributes = const {},
    this.triggerBuilder,
    this.animateOnToggle = false,
    this.opening,
    this.onReveal,
    this.focusTrigger,
    this.onComplete,
  });
  final String id, slot;
  final PanelOpening? opening;
  final bool open, keepMounted, hiddenUntilFound, animateOnToggle;
  final Component Function() builder;

  /// Builds an adjacent trigger with a reference only while the panel exists.
  final Component Function(bool panelPresent)? triggerBuilder;
  final Map<String, String> attributes;
  final void Function(web.Event)? onReveal;
  final void Function()? focusTrigger;
  final void Function(bool)? onComplete;
  @override
  State<DisclosurePanel> createState() => _PanelState();
}

class _PanelState extends State<DisclosurePanel> {
  final node = GlobalNodeKey<web.HTMLElement>();
  web.ResizeObserver? observer;
  FindableBinding? findable;
  web.HTMLElement? observed;
  bool changing = false, matchPending = false, showingMatch = false;
  int revision = 0;
  int? initialFrame;
  void Function()? cancelStartingFrame;
  ({String height, String width})? motionSize;
  ({int height, int width})? previousContent;

  bool ownerInert = false, exitInert = true;
  void Function()? stopWatchingInert;

  void watchExitInert(web.HTMLElement panel) {
    void noteOwnerWrite() {
      exitInert = panel.hasAttribute('inert');
      ownerInert = exitInert && !component.attributes.containsKey('inert');
    }

    final observer = web.MutationObserver(noteOwnerWrite.toJS)
      ..observe(
        panel,
        web.MutationObserverInit(
          attributes: true,
          attributeFilter: ['inert'.toJS].toJS,
        ),
      );
    stopWatchingInert = () {
      // Include a write from the same task as the animation completion.
      if (observer.takeRecords().toDart.isNotEmpty) noteOwnerWrite();
      observer.disconnect();
      stopWatchingInert = null;
    };
  }

  void writeSize(web.HTMLElement panel, String height, String width) {
    panel.style.setProperty('--${component.slot}-height', height);
    panel.style.setProperty('--${component.slot}-width', width);
  }

  Future<void> startOpening(web.HTMLElement panel) {
    final painted = Completer<void>();
    final stop = paintStartingStyle(panel, () {
      cancelStartingFrame = null;
      painted.complete();
    });
    cancelStartingFrame = () {
      stop();
      cancelStartingFrame = null;
      painted.complete();
    };
    return painted.future;
  }

  void reveal(web.Event event) {
    if (component.open || component.onReveal == null) return;
    setState(() => matchPending = true);
    component.onReveal!(event);
    // A veto or an unchanged controlled value leaves later openings animated.
    context.binding.addPostFrameCallback(() => matchPending = false);
  }

  @override
  void initState() {
    super.initState();
    if (!kIsWeb || !component.open || !component.animateOnToggle) return;
    initialFrame = web.window.requestAnimationFrame(
      ((num _) {
        initialFrame = null;
        if (!mounted || revision != 0) return;
        final panel = node.currentNode;
        if (panel == null) return;
        finishOpeningMotion(panel);
      }).toJS,
    );
  }

  @override
  void didUpdateComponent(DisclosurePanel old) {
    super.didUpdateComponent(old);
    if (old.open == component.open || !kIsWeb) return;
    cancelStartingFrame?.call();
    showingMatch =
        component.open &&
        (component.opening == null
            ? matchPending
            : component.opening == PanelOpening.instant);
    stopWatchingInert?.call();
    final panel = node.currentNode;
    motionSize = null;
    previousContent = null;
    Set<web.Animation>? previousAnimations;
    if (!component.open && panel != null) {
      // The exit styles are rendered after this update. A reversing CSS
      // transition may already be playing by the time settle reads it.
      previousAnimations = panel
          .getAnimations(web.GetAnimationsOptions(subtree: true))
          .toDart
          .where(startedBeforeThisFrame)
          .toSet();
      if (panel.matches(':focus-within') ||
          panel.contains(panel.ownerDocument?.activeElement)) {
        component.focusTrigger?.call();
      }
      ownerInert =
          !old.attributes.containsKey('inert') && panel.hasAttribute('inert');
      exitInert = true;
      final style = web.window.getComputedStyle(panel);
      motionSize = (height: style.height, width: style.width);
      previousContent = (height: panel.scrollHeight, width: panel.scrollWidth);
    }
    changing = true;
    final current = ++revision;
    context.binding.addPostFrameCallback(
      () => settle(current, previousAnimations),
    );
  }

  Future<void> settle(
    int current,
    Set<web.Animation>? previousAnimations,
  ) async {
    if (!mounted || current != revision) return;
    final panel = node.currentNode;
    if (panel != null) {
      // Children have reconciled. Keep an interrupted opening's visible size
      // unless this same update changed the content along that axis.
      if (motionSize case final size? when !component.open) {
        final height = panel.scrollHeight, width = panel.scrollWidth;
        motionSize = (
          height: height == previousContent?.height
              ? size.height
              : '${height}px',
          width: width == previousContent?.width ? size.width : '${width}px',
        );
        writeSize(panel, motionSize!.height, motionSize!.width);
      }
      if (!component.open) watchExitInert(panel);
      if (showingMatch) {
        finishOpeningMotion(panel);
        writeSize(panel, 'auto', 'auto');
      } else {
        if (component.open && component.animateOnToggle) {
          final painted = startOpening(panel);
          motionSize = (
            height: '${panel.scrollHeight}px',
            width: '${panel.scrollWidth}px',
          );
          writeSize(panel, motionSize!.height, motionSize!.width);
          await painted;
          if (!mounted || current != revision) return;
        }
        await (component.open
            ? waitForElementMotion(panel)
            : waitForExitMotion(panel, previous: previousAnimations));
      }
    }
    if (!mounted || current != revision) return;
    stopWatchingInert?.call();
    if (component.open && component.animateOnToggle && panel != null) {
      writeSize(panel, 'auto', 'auto');
    }
    setState(() => changing = false);
    component.onComplete?.call(component.open);
  }

  void observe() {
    if (!mounted) return;
    final panel = node.currentNode;
    if (panel == null) {
      observer?.disconnect();
      findable?.call();
      findable = null;
      observed = null;
      return;
    }
    void measure() {
      if (!mounted || !component.open) return;
      if (showingMatch) {
        writeSize(panel, 'auto', 'auto');
      } else {
        writeSize(panel, '${panel.scrollHeight}px', '${panel.scrollWidth}px');
      }
    }

    if (observed != panel) {
      observer?.disconnect();
      observer = null;
      findable?.call();
      observed = panel;
      ensureHiddenPartsStyle(panel);
      findable = bindFindable(
        panel,
        shown: () => !mounted || component.open || changing,
        findable: () => component.hiddenUntilFound,
        reveal: (event) {
          if (component.hiddenUntilFound) reveal(event);
        },
      );
    } else {
      findable?.check();
    }
    if (component.animateOnToggle) {
      observer?.disconnect();
      observer = null;
    } else {
      observer ??= web.ResizeObserver((() => measure()).toJS)..observe(panel);
      measure();
    }
  }

  @override
  void dispose() {
    cancelStartingFrame?.call();
    if (initialFrame case final frame?) web.window.cancelAnimationFrame(frame);
    stopWatchingInert?.call();
    observer?.disconnect();
    findable?.call();
    super.dispose();
  }

  @override
  Component build(BuildContext context) {
    final w = component;
    if (kIsWeb) context.binding.addPostFrameCallback(observe);
    final present = w.open || changing || w.keepMounted || w.hiddenUntilFound;
    if (w.triggerBuilder case final trigger?) {
      return Component.fragment([trigger(present), if (present) buildPanel(w)]);
    }
    return present ? buildPanel(w) : Component.fragment([]);
  }

  Component buildPanel(DisclosurePanel w) {
    final size = switch ((changing, w.open, w.animateOnToggle)) {
      (true, _, _) => motionSize,
      (false, false, _) => (height: '0px', width: '0px'),
      (false, true, true) => (height: 'auto', width: 'auto'),
      _ => null,
    };
    return div(
      id: w.id,
      key: node,
      attributes: {
        ...w.attributes,
        if (size != null)
          'style':
              "${w.attributes['style'] ?? ''};--${w.slot}-height:${size.height};--${w.slot}-width:${size.width}",
        'data-slot': w.slot,
        if (w.open) 'data-open': '' else 'data-closed': '',
        if (cancelStartingFrame != null) 'data-starting-style': '',
        if (changing && !w.open) 'data-ending-style': '',
        if (changing && !w.open && exitInert ||
            ownerInert && node.currentNode?.hasAttribute('inert') == true)
          'inert': '',
        ...hiddenAttrs(w.open || changing, w.hiddenUntilFound),
      },
      [w.builder()],
    );
  }
}
