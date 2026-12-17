import 'dart:async';
import 'dart:math' as math;

import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

final _pendingReset = Expando<void Function()>();

bool startedBeforeThisFrame(web.Animation animation) {
  final start = animation.startTime;
  if (animation.pending || start == null || !start.isA<JSNumber>()) {
    return false;
  }
  final clock = animation.timeline?.currentTime;
  if (clock == null || !clock.isA<JSNumber>()) return true;
  if ((start as JSNumber).toDartDouble + 2 >=
      (clock as JSNumber).toDartDouble) {
    return false;
  }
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

/// Whether an exit leaves [animation] alone: one that started before this
/// frame, like a long progress bar inside, or one paused, which would hold the
/// exit until its deadline.
bool _outlivesExit(web.Animation animation) =>
    animation.playState == 'paused' || startedBeforeThisFrame(animation);

/// An exit waits for effects started this frame, including a script-driven
/// sheet release. Older or paused animations on the element or its children
/// can continue.
Future<void>? waitForExitMotion(
  web.HTMLElement element, {
  Set<web.Animation>? previous,
}) {
  final running = _timedMotion(
    element,
    ignore: previous == null
        ? _outlivesExit
        : (a) => a.playState == 'paused' || previous.contains(a),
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
  final completion = Completer<void>();
  _waitForAnimations(
    running.map((motion) => motion.animation),
    longest,
    completion.complete,
  );
  await completion.future;
}

void finishOpeningMotion(web.HTMLElement panel) {
  for (final motion in _timedMotion(panel, subtree: false)) {
    if (motion.animation.playbackRate != 0) motion.animation.finish();
  }
}

final _starting =
    <web.HTMLElement, bool Function(web.CSSTransition) Function()>{};

/// Finishes transitions from freshly shown panels together before the next
/// frame. A descendant that changed after the starting write keeps its motion.
void Function() _queueStartingTransitions(web.HTMLElement panel) {
  final changed = <web.Node>{};
  void record(Iterable<web.MutationRecord> records) {
    for (final record in records) {
      if (record.type == 'attributes') {
        changed.add(record.target);
      } else {
        for (var index = 0; index < record.addedNodes.length; index++) {
          if (record.addedNodes.item(index) case final node?) changed.add(node);
        }
      }
    }
  }

  final observer =
      web.MutationObserver(
        ((JSArray<web.MutationRecord> records) => record(records.toDart)).toJS,
      )..observe(
        panel,
        web.MutationObserverInit(
          attributes: true,
          childList: true,
          subtree: true,
        ),
      );
  if (_starting.isEmpty) {
    scheduleMicrotask(() {
      final entries = _starting.entries.toList();
      _starting.clear();
      // Read every panel's effects first. Finishing an effect writes styles.
      final transitions = <web.Animation>[];
      for (final entry in entries) {
        final applies = entry.value();
        for (final animation
            in entry.key
                .getAnimations(web.GetAnimationsOptions(subtree: true))
                .toDart) {
          if (animation.isA<web.CSSTransition>() &&
              applies(animation as web.CSSTransition)) {
            transitions.add(animation);
          }
        }
      }
      for (final animation in transitions) {
        try {
          animation.finish();
        } catch (_) {
          // A transition with no playback rate can't finish here.
        }
      }
    });
  }
  _starting[panel] = () {
    record(observer.takeRecords().toDart);
    observer.disconnect();
    return (transition) {
      final target = (transition.effect as web.KeyframeEffect?)?.target;
      for (
        web.Node? node = target;
        node != null && node != panel;
        node = node.parentNode
      ) {
        if (changed.contains(node)) return false;
      }
      return true;
    };
  };
  return () {
    observer.disconnect();
    _starting.remove(panel);
  };
}

void Function() paintStartingStyle(
  web.HTMLElement panel,
  void Function() painted, {
  bool freshlyShown = false,
}) {
  _pendingReset[panel]?.call();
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
  void Function()? cancelBatch;
  if (freshlyShown) {
    panel.setAttribute('data-starting-style', '');
    cancelBatch = _queueStartingTransitions(panel);
  } else {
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
  }

  final view = panel.ownerDocument?.defaultView ?? web.window;
  Timer? timer;
  bool pending = true;
  final frame = view.requestAnimationFrame(
    ((num _) {
      timer = Timer(Duration.zero, () {
        pending = false;
        panel.removeAttribute('data-starting-style');
        painted();
      });
    }).toJS,
  );
  return () {
    if (!pending) return;
    pending = false;
    cancelBatch?.call();
    view.cancelAnimationFrame(frame);
    timer?.cancel();
    panel.removeAttribute('data-starting-style');
  };
}

double _cssMilliseconds(web.CSSStyleDeclaration style) {
  List<double> times(String list) => list.split(',').map((token) {
    final value = token.trim();
    if (value.endsWith('ms')) {
      return double.tryParse(value.substring(0, value.length - 2)) ?? 0.0;
    }
    if (value.endsWith('s')) {
      return (double.tryParse(value.substring(0, value.length - 1)) ?? 0) *
          1000.0;
    }
    return 0.0;
  }).toList();
  double longest(String duration, String delay, String iterations) {
    final durations = times(duration), delays = times(delay);
    final counts = iterations
        .split(',')
        .map((n) => double.tryParse(n.trim()) ?? 1.0)
        .toList();
    double longest = 0;
    for (var i = 0; i < durations.length; i++) {
      final count = counts[i % counts.length];
      longest = math.max(
        longest,
        durations[i] * (count == 0 ? 1 : count) + delays[i % delays.length],
      );
    }
    return longest;
  }

  return math.max(
    longest(style.transitionDuration, style.transitionDelay, '1'),
    longest(
      style.animationDuration,
      style.animationDelay,
      style.animationIterationCount,
    ),
  );
}

@JS('Reflect.has')
external bool _hasProperty(JSObject target, String property);

/// Calls done synchronously if no clock-driven motion qualifies. Otherwise
/// both finished promises and the CSS/script deadline can settle the wait.
void Function() _whenFinished(
  web.HTMLElement element,
  void Function() done, {
  bool exiting = false,
}) {
  final running = element
      .getAnimations(web.GetAnimationsOptions(subtree: true))
      .toDart
      .where((animation) {
        final timeline = animation.timeline;
        if (timeline != null && _hasProperty(timeline, 'source')) return false;
        return !exiting || !_outlivesExit(animation);
      })
      .toList();
  if (running.isEmpty) {
    done();
    return () {};
  }
  final view = element.ownerDocument?.defaultView ?? web.window;
  var remaining = math.max(
    _cssMilliseconds(view.getComputedStyle(element)),
    _cssMilliseconds(view.getComputedStyle(element, '::backdrop')),
  );
  for (final animation in running) {
    final timing = animation.effect?.getComputedTiming();
    final end = timing?.endTime, local = timing?.localTime;
    if (end != null && end.isA<JSNumber>()) {
      final ms = (end as JSNumber).toDartDouble;
      final elapsed = local != null && local.isA<JSNumber>()
          ? (local as JSNumber).toDartDouble
          : 0;
      if (ms.isFinite) remaining = math.max(remaining, ms - elapsed);
    }
  }
  return _waitForAnimations(running, remaining, done);
}

void Function() _waitForAnimations(
  Iterable<web.Animation> running,
  double remaining,
  void Function() done,
) {
  void Function()? notify = done;
  late final Timer timer;
  void finish() {
    final callback = notify;
    notify = null;
    timer.cancel();
    callback?.call();
  }

  timer = Timer(
    Duration(milliseconds: (remaining + 50).clamp(0, 0x7fffffff).ceil()),
    finish,
  );
  Future.wait(
    running.map((animation) async {
      try {
        await animation.finished.toDart;
      } catch (_) {
        /* A cancelled effect has settled. */
      }
    }),
  ).then((_) => finish());
  return () {
    notify = null;
    timer.cancel();
  };
}

/// Paints the element's starting style for one frame. The optional callback
/// runs after its entrance motion and that of its descendants have finished.
void Function() animateIn(
  web.HTMLElement element, [
  void Function()? done,
  bool freshlyShown = false,
]) {
  void Function()? stopWaiting;
  final cancelFrame = paintStartingStyle(element, () {
    if (done != null) stopWaiting = _whenFinished(element, done);
  }, freshlyShown: freshlyShown);
  return () {
    cancelFrame();
    stopWaiting?.call();
  };
}

/// Makes an exiting element inert while its new animations run. The completion
/// callback can unmount it. A mounted element clears its exit style after paint.
void Function() animateOut(web.HTMLElement element, void Function() done) {
  _pendingReset[element]?.call();
  element.removeAttribute('data-starting-style');
  element.setAttribute('data-ending-style', '');
  final inert = element.hasAttribute('inert');
  if (!inert) element.setAttribute('inert', '');
  var ownerWrote = false;
  final observer =
      web.MutationObserver(
        (() {
          ownerWrote = true;
        }).toJS,
      )..observe(
        element,
        web.MutationObserverInit(
          attributes: true,
          attributeFilter: ['inert'.toJS].toJS,
        ),
      );
  final view = element.ownerDocument?.defaultView ?? web.window;
  int? frame;
  var resetDone = false;
  void reset() {
    if (resetDone) return;
    resetDone = true;
    if (frame != null) view.cancelAnimationFrame(frame!);
    _pendingReset[element] = null;
    element.removeAttribute('data-ending-style');
    final written = ownerWrote || observer.takeRecords().toDart.isNotEmpty;
    observer.disconnect();
    if (!written) element.toggleAttribute('inert', inert);
  }

  var animated = false;
  final stop = _whenFinished(element, () {
    if (animated) {
      _pendingReset[element] = reset;
      frame = view.requestAnimationFrame(
        ((num _) {
          frame = view.requestAnimationFrame(((num _) => reset()).toJS);
        }).toJS,
      );
    } else {
      reset();
    }
    done();
  }, exiting: true);
  animated = true;
  return () {
    stop();
    reset();
  };
}
