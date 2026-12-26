import 'debug_log.dart';
import 'primitive.dart';
import 'primitive_schema.dart';
import 'toast.dart';

class SdkToastRegionOptions {
  const SdkToastRegionOptions({
    required this.toaster,
    this.side = ToastSide.bottom,
    this.align = ToastAlign.end,
    this.maxVisible = 3,
    this.expanded = false,
    this.pauseOnHover = true,
    this.pauseOnWindowBlur = true,
    this.shortcut = 'F6',
    this.pendingAnnouncement = 'Loading',
    this.label = 'Notifications',
    this.id,
    this.debug = false,
  });

  /// The queue the region shows.
  final Toaster toaster;
  final ToastSide side;
  final ToastAlign align;
  final int maxVisible;
  final bool pauseOnHover, pauseOnWindowBlur;

  /// Keeps the stack expanded, as hovering or focusing it does.
  final bool expanded;

  /// Moves focus to the region and back. Null disables it.
  final String? shortcut;
  final String pendingAnnouncement, label;

  /// Names the region in [debug] lines.
  final String? id;

  /// Prints each toast action's pending and error changes, like
  /// `toast#r pending: true (action)`.
  final bool debug;
}

typedef ToastRegionState = ({
  String label,
  ToastSide side,
  ToastAlign align,
  bool expanded,
  bool paused,
  bool empty,
  String? shortcut,

  /// The pending announcement, once an action has been pending a second.
  String? announcement,
  void Function(String reason) pause,
  void Function(String reason) resume,
});

/// One toast. Call [finishExit] when a leaving toast's exit animation ends,
/// and [swipe] with a drag's travel and velocity when it is released.
typedef ToastState = ({
  String id,
  ToastEntry toast,
  int index,
  bool leaving,
  bool pending,
  bool paused,
  Object? error,
  void Function() finishExit,
  bool Function(ToastDismissReason reason) dismiss,
  bool Function(
    double dx,
    double dy, {
    required double vx,
    required double vy,
    bool rtl,
  })
  swipe,
});
typedef ToastTextState = ({String id, String? text});
typedef ToastActionState = ({
  String? label,
  String? href,
  bool pending,
  void Function() press,
});
typedef ToastRegionParts = ({
  PrimitiveSlot<void, ToastRegionState> region,
  PrimitiveSlot<void, ({List<ToastRegionItem> items, bool expanded})> list,
  PrimitiveSlot<String, ToastState> root,
  PrimitiveSlot<String, ToastTextState> title,
  PrimitiveSlot<String, ToastTextState> description,
  PrimitiveSlot<String, ToastProgressState?> progress,
  PrimitiveSlot<String, ToastActionState> action,
  PrimitiveSlot<String, ToastActionState> close,
});

class ToastRegionApi {
  ToastRegionApi._(this._context) {
    Toaster? toaster;
    void Function()? detach;
    void bind(SdkToastRegionOptions options) {
      if (!identical(options.toaster, toaster)) {
        detach?.call();
        _region?.dispose();
        toaster = options.toaster;
        final region = ToastRegionController(
          options.toaster,
          maxVisible: options.maxVisible,
          pauseOnHover: options.pauseOnHover,
          pauseOnWindowBlur: options.pauseOnWindowBlur,
        );
        _region = region;
        detach = _context.listenTo(region, _sync);
        if (_attached) region.attach();
      } else {
        region.maxVisible = options.maxVisible;
        region.updatePauses(
          hover: options.pauseOnHover,
          windowBlur: options.pauseOnWindowBlur,
        );
      }
      _sync();
    }

    bind(_context.options);
    _context.onOptions(bind);
    _context.onDispose(() {
      detach?.call();
      _region?.dispose();
    });
  }

  final PrimitiveContext<SdkToastRegionOptions, List<String>> _context;
  ToastRegionController? _region;
  bool _attached = false;
  ToastRegionController get region => _region!;
  SdkToastRegionOptions get options => _context.options;
  Toaster get toaster => options.toaster;

  final _loggedPending = <String>{};
  final _loggedErrors = <String, Object>{};

  void _log() {
    final ids = {
      ..._loggedPending,
      ..._loggedErrors.keys,
      for (final t in toaster.entries) t.id,
    };
    for (final id in ids) {
      final pending = toaster.pending(id), error = toaster.error(id);
      if (options.debug && pending != _loggedPending.contains(id)) {
        debugLog('toast', options.id, 'pending', pending, 'action');
      }
      if (options.debug && error != _loggedErrors[id]) {
        debugLog('toast', options.id, 'error', error, 'action');
      }
      pending ? _loggedPending.add(id) : _loggedPending.remove(id);
      error == null ? _loggedErrors.remove(id) : _loggedErrors[id] = error;
    }
  }

  void _sync() {
    _log();
    if (!_context.setState([for (final t in region.visible) t.id])) {
      _context.notifyListeners();
    }
  }

  /// Starts timers once the region is rendered on a client.
  void attach() {
    if (_attached || !_context.mounted) return;
    _attached = true;
    region.attach();
  }

  ToastEntry? _entry(String id) {
    for (final item in region.items) {
      if (item.toast.id == id) return item.toast;
    }
    return null;
  }

  ToastState _toast(String id) {
    final item = region.items.where((r) => r.toast.id == id).firstOrNull;
    final toast = item?.toast ?? toaster.entry(id);
    if (toast == null) throw StateError('No toast $id.');
    return (
      id: id,
      toast: toast,
      index: item?.index ?? 0,
      leaving: item?.leaving ?? false,
      pending: toaster.pending(id),
      paused: item?.leaving != true && region.progress(id)?.paused == true,
      error: toaster.error(id),
      finishExit: () => region.finishExit(toast),
      dismiss: (reason) =>
          _context.mounted && toaster.dismiss(id, reason: reason),
      swipe: (dx, dy, {required vx, required vy, rtl = false}) =>
          _context.mounted &&
          toastSwipeDismisses(
            dx,
            dy,
            vx: vx,
            vy: vy,
            side: options.side,
            align: options.align,
            rtl: rtl,
          ) &&
          toaster.dismiss(id, reason: ToastDismissReason.swipe),
    );
  }

  /// Whether a person can dismiss the toast [id], or null while it isn't shown.
  bool? _dismissible(String id) =>
      region.visible.where((toast) => toast.id == id).firstOrNull?.dismissible;

  ToastActionState _action(String id, {required bool cancel}) {
    final toast = _entry(id) ?? toaster.entry(id);
    final action = cancel ? toast?.cancel : toast?.action;
    return (
      label: action?.label,
      href: action?.href,
      pending: toaster.pending(id),
      press: () {
        if (!_context.mounted) return;
        if (cancel && action == null) {
          toaster.dismiss(id, reason: ToastDismissReason.closePress);
        } else {
          toaster.activate(id, cancel: cancel);
        }
      },
    );
  }
}

final toastRegionPrimitive =
    PrimitiveDefinition<
      SdkToastRegionOptions,
      List<String>,
      ToastRegionApi,
      ToastRegionParts
    >(
      name: 'toast',
      schema: primitiveSchemas['toastRegion']!,
      initial: (options) => [
        for (final t in options.toaster.entries.take(options.maxVisible)) t.id,
      ],
      api: ToastRegionApi._,
      observedKey: 'items',
      // A region is on the page for an agent only while it holds a toast.
      agentShown: (items) => items.isNotEmpty,
      agentActions: (_, api) => api.region.visible.isEmpty
          ? const {}
          : {
              'dismiss': (args) =>
                  args.length == 1 &&
                  args.single is String &&
                  api._dismissible(args.single as String) == true &&
                  api.toaster.dismiss(args.single as String),
            },
      agentRefusal: (api, step, name) {
        if (step.action != 'dismiss') return null;
        final id = step.arguments.firstOrNull;
        return switch (id is String ? api._dismissible(id) : null) {
          true => null,
          false => "A person can't dismiss the toast $id in $name either.",
          null => '$name shows no toast $id now.',
        };
      },
      parts: (_, api) => (
        region: PrimitiveSlot<void, ToastRegionState>((_) {
          final o = api.options;
          return (
            label: o.label,
            side: o.side,
            align: o.align,
            expanded: o.expanded || api.region.expanded,
            paused: api.region.paused,
            empty: api.region.items.isEmpty,
            shortcut: o.shortcut,
            announcement: api.region.announcePending
                ? o.pendingAnnouncement
                : null,
            pause: api.region.pause,
            resume: api.region.resume,
          );
        }),
        list:
            PrimitiveSlot<void, ({List<ToastRegionItem> items, bool expanded})>(
              (_) => (
                items: api.region.items,
                expanded: api.options.expanded || api.region.expanded,
              ),
            ),
        root: PrimitiveSlot<String, ToastState>(api._toast),
        title: PrimitiveSlot<String, ToastTextState>(
          (id) => (id: '$id-title', text: api._entry(id)?.title),
        ),
        description: PrimitiveSlot<String, ToastTextState>(
          (id) => (id: '$id-description', text: api._entry(id)?.description),
        ),
        progress: PrimitiveSlot<String, ToastProgressState?>(
          (id) => api.region.progress(id),
        ),
        action: PrimitiveSlot<String, ToastActionState>(
          (id) => api._action(id, cancel: false),
        ),
        close: PrimitiveSlot<String, ToastActionState>(
          (id) => api._action(id, cancel: true),
        ),
      ),
    );
