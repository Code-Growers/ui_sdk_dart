import 'dart:async';

import 'part_styles.dart';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

bool _startedBeforeThisFrame(web.Animation animation) {
  final start = animation.startTime;
  if (animation.pending || start == null || !start.isA<JSNumber>())
    return false;
  final clock = animation.timeline?.currentTime;
  if (clock == null || !clock.isA<JSNumber>()) return true;
  if ((start as JSNumber).toDartDouble >= (clock as JSNumber).toDartDouble)
    return false;
  // Firefox rounds startTime and the timeline separately. Its first sample
  // can still be at zero even when those two readings differ slightly.
  final local = animation.effect?.getComputedTiming().localTime;
  return !(animation.playbackRate > 0 &&
      local != null &&
      local.isA<JSNumber>() &&
      (local as JSNumber).toDartDouble == 0);
}

Iterable<({web.Animation animation, double remainingMs})> _timedMotion(
  web.HTMLElement element, {
  bool subtree = true,
  bool Function(web.Animation)? ignore,
}) sync* {
  final animations = element.getAnimations(
    web.GetAnimationsOptions(subtree: subtree),
  );
  for (final animation in animations.toDart) {
    if (ignore?.call(animation) == true) continue;
    final timing = animation.effect?.getComputedTiming();
    final endTime = timing?.endTime;
    // Scroll timelines use percentages. Infinite effects have no exit deadline.
    if (endTime == null || !endTime.isA<JSNumber>()) continue;
    final end = (endTime as JSNumber).toDartDouble;
    if (!end.isFinite) continue;
    final localTime = timing?.localTime;
    final elapsed = localTime != null && localTime.isA<JSNumber>()
        ? (localTime as JSNumber).toDartDouble
        : 0.0;
    final rate = animation.playbackRate;
    final remaining = rate < 0 ? elapsed : end - elapsed;
    yield (
      animation: animation,
      remainingMs: remaining / (rate == 0 ? 1 : rate.abs()),
    );
  }
}

Future<void> waitForElementMotion(web.HTMLElement element) =>
    _waitForMotion(_timedMotion(element).toList());

/// An exit waits for effects started this frame, including a script-driven
/// sheet release. Older animations on the element or its children can continue.
Future<void>? waitForExitMotion(
  web.HTMLElement element, {
  Set<web.Animation>? previous,
}) {
  final running = _timedMotion(
    element,
    ignore: previous?.contains ?? _startedBeforeThisFrame,
  ).toList();
  return running.isEmpty ? null : _waitForMotion(running);
}

Future<void> _waitForMotion(
  List<({web.Animation animation, double remainingMs})> running,
) async {
  if (running.isEmpty) return;
  var longest = 0.0;
  for (final motion in running) {
    if (motion.remainingMs > longest) longest = motion.remainingMs;
  }
  // A paused animation never resolves finished. Leave room for the final paint.
  const maxTimerMilliseconds = 0x7fffffff;
  final deadline = Duration(
    milliseconds: (longest + 50).clamp(0, maxTimerMilliseconds).ceil(),
  );
  await Future.wait(
    running.map((motion) async {
      try {
        await motion.animation.finished.toDart;
      } catch (_) {
        // Cancelled transitions are already settled.
      }
    }),
  ).timeout(deadline, onTimeout: () => []);
}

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
    this.animateOnToggle = false,
    this.onReveal,
    this.focusTrigger,
    this.onComplete,
  });
  final String id, slot;
  final bool open, keepMounted, hiddenUntilFound, animateOnToggle;
  final Component Function() builder;
  final Map<String, String> attributes;
  final void Function()? onReveal, focusTrigger;
  final void Function(bool)? onComplete;
  @override
  State<DisclosurePanel> createState() => _PanelState();
}

class _PanelState extends State<DisclosurePanel> {
  final node = GlobalNodeKey<web.HTMLElement>();
  web.ResizeObserver? observer;
  web.MutationObserver? hiddenObserver;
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

  void finishOpeningMotion(web.HTMLElement panel) {
    for (final motion in _timedMotion(panel, subtree: false)) {
      if (motion.animation.playbackRate != 0) motion.animation.finish();
    }
  }

  Future<void> startOpening(web.HTMLElement panel) {
    final before = <(web.Element?, String)>{};
    bool panelWasMoving = false;
    List<web.CSSTransition> transitions() => panel
        .getAnimations(web.GetAnimationsOptions(subtree: true))
        .toDart
        .where((a) => a.isA<web.CSSTransition>())
        .cast<web.CSSTransition>()
        .toList();
    (web.Element?, String) property(web.CSSTransition transition) => (
      (transition.effect as web.KeyframeEffect?)?.target,
      transition.transitionProperty,
    );
    for (final transition in transitions()) {
      final key = property(transition);
      before.add(key);
      if (key.$1 == panel) panelWasMoving = true;
    }
    panel.setAttribute('data-starting-style', '');
    if (!panelWasMoving) {
      // Jump to the starting style while leaving existing child transitions alone.
      for (final transition in transitions()) {
        if (!before.contains(property(transition))) transition.finish();
      }
    }
    final painted = Completer<void>();
    Timer? timer;
    void finish() {
      cancelStartingFrame = null;
      panel.removeAttribute('data-starting-style');
      painted.complete();
    }

    final frame = web.window.requestAnimationFrame(
      ((num _) {
        timer = Timer(Duration.zero, finish);
      }).toJS,
    );
    cancelStartingFrame = () {
      web.window.cancelAnimationFrame(frame);
      timer?.cancel();
      finish();
    };
    return painted.future;
  }

  void reveal() {
    if (component.open || component.onReveal == null) return;
    setState(() => matchPending = true);
    component.onReveal!();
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
    showingMatch = component.open && matchPending;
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
          .where(_startedBeforeThisFrame)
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
      hiddenObserver?.disconnect();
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

    void restoreHiddenState() {
      if (!mounted || component.open || changing) return;
      final hidden = panel.getAttribute('hidden');
      if (component.hiddenUntilFound && hidden != 'until-found') {
        // The browser removes hidden after a match, even if opening was vetoed.
        panel.setAttribute('hidden', 'until-found');
      } else if (!component.hiddenUntilFound && hidden == 'until-found') {
        panel.setAttribute('hidden', '');
      }
    }

    if (observed != panel) {
      observer?.disconnect();
      observer = null;
      hiddenObserver?.disconnect();
      observed = panel;
      ensureHiddenPartsStyle(panel);
      hiddenObserver = web.MutationObserver(restoreHiddenState.toJS)
        ..observe(
          panel,
          web.MutationObserverInit(
            attributes: true,
            attributeFilter: ['hidden'.toJS].toJS,
          ),
        );
    }
    restoreHiddenState();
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
    hiddenObserver?.disconnect();
    super.dispose();
  }

  @override
  Component build(BuildContext context) {
    final w = component;
    if (kIsWeb) context.binding.addPostFrameCallback(observe);
    if (!w.open && !changing && !w.keepMounted && !w.hiddenUntilFound)
      return Component.fragment([]);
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
        if (!w.open && !changing)
          'hidden': w.hiddenUntilFound ? 'until-found' : '',
      },
      events: {if (w.hiddenUntilFound) 'beforematch': (_) => reveal()},
      [w.builder()],
    );
  }
}
