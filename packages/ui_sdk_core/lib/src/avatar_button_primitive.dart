import 'dart:async';

import 'action.dart';
import 'avatar.dart';
import 'debug_log.dart';
import 'change_source.dart';
import 'devtools.dart';
import 'primitive.dart';
import 'primitive_schema.dart';

class SdkAvatarOptions {
  const SdkAvatarOptions({
    this.fallbackDelay = Duration.zero,
    this.onLoadingStatusChange,
  });

  /// How long the fallback waits before it shows.
  final Duration fallbackDelay;
  final void Function(AvatarStatus status, AvatarReason reason)?
  onLoadingStatusChange;
}

/// An image part reports its source with [source] and its outcome with
/// [settle]; outcomes of a replaced source are ignored.
typedef AvatarImageState = ({
  AvatarStatus status,
  bool visible,
  void Function({required bool hasImage, bool? loaded}) source,
  void Function({required bool loaded}) settle,
});
typedef AvatarFallbackState = ({AvatarStatus status, bool visible});
typedef AvatarParts = ({
  PrimitiveSlot<void, ({AvatarStatus status})> root,
  PrimitiveSlot<void, AvatarImageState> image,
  PrimitiveSlot<Duration?, AvatarFallbackState> fallback,
});

class AvatarApi {
  AvatarApi._(this._context)
    : controller = AvatarController(
        delay: _context.options.fallbackDelay,
        onStatus: (status, reason) =>
            _context.options.onLoadingStatusChange?.call(status, reason),
      ) {
    void sync() => _context.setState(controller.status);
    final detach = _context.listenTo(controller, () {
      sync();
      _context.notifyListeners();
    });
    controller.mount();
    _context.onOptions((options) => controller.setDelay(options.fallbackDelay));
    _context.onDispose(() {
      detach();
      controller.dispose();
      for (final timer in _timers.values) {
        timer.cancel();
      }
    });
  }

  final PrimitiveContext<SdkAvatarOptions, AvatarStatus> _context;
  final AvatarController controller;
  final _timers = <Duration, Timer>{};
  final _elapsed = <Duration>{};
  final _mounted = <Duration, int>{};
  int _generation = 0;

  AvatarStatus get status => controller.status;

  void source({required bool hasImage, bool? loaded}) {
    if (_context.mounted) {
      _generation = controller.sourceChanged(
        hasImage: hasImage,
        loaded: loaded,
      );
    }
  }

  void settle({required bool loaded}) {
    if (_context.mounted) controller.settle(_generation, loaded: loaded);
  }

  /// Whether a fallback with its own [delay] shows.
  bool fallbackVisible(Duration? delay) =>
      status != AvatarStatus.loaded &&
      (delay == null
          ? controller.delayElapsed
          : delay <= Duration.zero || _elapsed.contains(delay));

  PrimitivePartBinding _fallback(Map<String, Object?> props) {
    Duration? delay(Map<String, Object?> props) => switch (props['delay']) {
      final Duration d => d,
      final num ms => Duration(milliseconds: ms.round()),
      _ => null,
    };
    void start(Duration? d) {
      if (d == null || d <= Duration.zero) return;
      _mounted[d] = (_mounted[d] ?? 0) + 1;
      if (_elapsed.contains(d) || _timers.containsKey(d)) return;
      _timers[d] = Timer(d, () {
        _timers.remove(d);
        _elapsed.add(d);
        if (_context.mounted) _context.notifyListeners();
      });
    }

    void stop(Duration? d) {
      if (d == null || d <= Duration.zero) return;
      final left = (_mounted[d] ?? 1) - 1;
      if (left > 0) {
        _mounted[d] = left;
        return;
      }
      _mounted.remove(d);
      _timers.remove(d)?.cancel();
    }

    var current = delay(props);
    start(current);
    return (
      update: (props) {
        final next = delay(props);
        if (next == current) return;
        stop(current);
        start(current = next);
      },
      dispose: () => stop(current),
    );
  }
}

final avatarPrimitive =
    PrimitiveDefinition<SdkAvatarOptions, AvatarStatus, AvatarApi, AvatarParts>(
      name: 'avatar',
      schema: primitiveSchemas['avatar']!,
      initial: (_) => AvatarStatus.idle,
      api: AvatarApi._,
      bindings: (api) => {'fallback': api._fallback},
      parts: (_, api) => (
        root: PrimitiveSlot<void, ({AvatarStatus status})>(
          (_) => (status: api.status),
        ),
        image: PrimitiveSlot<void, AvatarImageState>(
          (_) => (
            status: api.status,
            visible: api.status == AvatarStatus.loaded,
            source: api.source,
            settle: api.settle,
          ),
        ),
        fallback: PrimitiveSlot<Duration?, AvatarFallbackState>(
          (delay) => (status: api.status, visible: api.fallbackVisible(delay)),
        ),
      ),
    );

enum SdkButtonType { button, submit, reset }

class SdkButtonOptions {
  const SdkButtonOptions({
    this.action,
    this.disabled = false,
    this.focusableWhenDisabled = false,
    this.type = SdkButtonType.button,
    this.pendingAnnouncement = 'Loading',
    this.id,
    this.debug = false,
  });

  /// Names the button in [debug] lines.
  final String? id;

  /// Prints each pending and error change a press makes.
  final bool debug;

  /// Runs on a press. A returned future holds the button pending.
  final FutureOr<void> Function()? action;
  final bool disabled, focusableWhenDisabled;
  final SdkButtonType type;

  /// Announced once an action has been pending for a second.
  final String pendingAnnouncement;
}

typedef ButtonRootState = ({
  bool disabled,
  bool focusable,
  bool pending,
  Object? error,
  SdkButtonType type,

  /// The announcement to render in a live region, once it is due.
  String? announcement,
  void Function() press,
});
typedef ButtonParts = ({PrimitiveSlot<void, ButtonRootState> root});

class ButtonApi {
  ButtonApi._(this._context) {
    _context.onDispose(_announcements.clear);
  }

  final PrimitiveContext<SdkButtonOptions, bool> _context;
  final action = ButtonAction();
  final _announcements = PendingAnnouncements();

  SdkButtonOptions get options => _context.options;
  bool get disabled => options.disabled || _context.formDisabled;
  bool get pending => action.pending;

  /// Runs the action unless the button is disabled or already running.
  Future<void> press() {
    final run = options.action;
    if (!_context.mounted || disabled || run == null) return Future.value();
    return action.press(run, changed: _changed);
  }

  bool _loggedPending = false;
  Object? _loggedError;

  void _changed() {
    if (!_context.mounted) return;
    void dev(String key, Object? value) => SdkDevtools.emit(
      DevEvent(
        type: 'change',
        component: 'button',
        id: options.id,
        key: key,
        value: value,
        reason: 'action',
        source: currentChangeSource,
      ),
    );
    if (action.pending != _loggedPending) {
      if (options.debug) {
        debugLog('button', options.id, 'pending', action.pending, 'action');
      }
      dev('pending', action.pending);
    }
    if (action.error != _loggedError) {
      if (options.debug) {
        debugLog('button', options.id, 'error', action.error, 'action');
      }
      dev('error', action.error);
    }
    _loggedPending = action.pending;
    _loggedError = action.error;
    _announcements.update('press', action.pending, _changed);
    if (!_context.setState(action.pending)) _context.notifyListeners();
  }
}

final buttonPrimitive =
    PrimitiveDefinition<SdkButtonOptions, bool, ButtonApi, ButtonParts>(
      name: 'button',
      schema: primitiveSchemas['button']!,
      initial: (_) => false,
      api: ButtonApi._,
      observedKey: 'pending',
      agentActions: (options, api) =>
          api.disabled || api.pending || options.action == null
          ? const {}
          : {
              'press': (args) {
                if (args.isNotEmpty) return false;
                unawaited(api.press());
                return true;
              },
            },
      parts: (_, api) => (
        root: PrimitiveSlot<void, ButtonRootState>(
          (_) => (
            disabled: api.disabled,
            focusable: !api.disabled || api.options.focusableWhenDisabled,
            pending: api.pending,
            error: api.action.error,
            type: api.options.type,
            announcement: api._announcements.active
                ? api.options.pendingAnnouncement
                : null,
            press: () => unawaited(api.press()),
          ),
        ),
      ),
    );
