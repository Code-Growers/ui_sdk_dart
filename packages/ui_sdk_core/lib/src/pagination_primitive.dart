import 'dart:async';

import 'observation.dart';
import 'pagination.dart';
import 'primitive.dart';
import 'primitive_schema.dart';

class SdkPaginationOptions {
  /// Renders [controller]'s page and page count.
  const SdkPaginationOptions({
    required PaginationController this.controller,
    this.siblings = 1,
    this.boundaries = 1,
    this.disabled = false,
    this.getHref,
    this.itemLabel = defaultPageLabel,
  }) : page = null,
       defaultPage = 1,
       onPageChange = null,
       pageCount = null,
       total = 0,
       pageSize = 10;

  /// Creates a pagination controller for each mount. A non-null [page] gives
  /// ownership of the page to the caller. Give either [pageCount] or [total]
  /// and [pageSize].
  const SdkPaginationOptions.declarative({
    this.page,
    this.defaultPage = 1,
    this.onPageChange,
    this.pageCount,
    this.total = 0,
    this.pageSize = 10,
    this.siblings = 1,
    this.boundaries = 1,
    this.disabled = false,
    this.getHref,
    this.itemLabel = defaultPageLabel,
  }) : controller = null;

  final PaginationController? controller;
  final int? page, pageCount;
  final int defaultPage, total, pageSize;
  final void Function(PageChange change)? onPageChange;

  /// Pages shown beside the current page and at each end of the range.
  final int siblings, boundaries;
  final bool disabled;

  /// Makes each control a link to the returned address.
  final String Function(int page)? getHref;
  final String Function(PageAction action, int page) itemLabel;
}

/// A null entry in [range] is a gap rendered by an ellipsis part.
typedef PaginationRootState = ({
  int page,
  int pageCount,
  List<int?> range,
  bool disabled,
});
typedef PaginationListState = ({List<int?> range});
typedef PaginationItemState = ({bool disabled});

/// A page link or a first, previous, next or last control. Call [press] on
/// activation. It returns false when a link should not follow [href]: the
/// control is disabled or the page change was refused.
typedef PaginationLinkState = ({
  PageAction action,
  int page,
  bool current,
  String label,
  String? href,
  bool disabled,
  bool Function() press,
});
typedef PaginationEllipsisState = ({String text});

typedef PaginationParts = ({
  PrimitiveSlot<void, PaginationRootState> root,
  PrimitiveSlot<void, PaginationListState> list,
  PrimitiveSlot<void, PaginationItemState> item,
  PrimitiveSlot<int, PaginationLinkState> link,
  PrimitiveSlot<void, PaginationLinkState> previous,
  PrimitiveSlot<void, PaginationLinkState> next,
  PrimitiveSlot<void, PaginationLinkState> first,
  PrimitiveSlot<void, PaginationLinkState> last,
  PrimitiveSlot<void, PaginationEllipsisState> ellipsis,
});

class PaginationApi {
  PaginationApi._(this._context) {
    SdkPaginationOptions? previous;
    void Function()? detach;
    void sync() {
      if (!_context.setState(controller.page)) _context.notifyListeners();
    }

    void bind(SdkPaginationOptions options) {
      final old = previous;
      previous = options;
      final supplied = options.controller;
      final replace =
          old == null ||
          !identical(old.controller, supplied) ||
          supplied == null && (old.page == null) != (options.page == null);
      if (replace) {
        detach?.call();
        _held.clear();
        final previousController = old == null ? null : _controller;
        _controller =
            supplied ??
            PaginationController(
              pageCount: options.pageCount,
              total: options.total,
              pageSize: options.pageSize,
              initial:
                  options.page ??
                  previousController?.page ??
                  options.defaultPage,
              controlled: options.page != null,
              onPageChange: (change) =>
                  _context.options.onPageChange?.call(change),
            );
        detach = _context.listenTo(controller, sync);
      } else if (supplied == null) {
        controller.updateCount(
          pageCount: options.pageCount,
          total: options.total,
          pageSize: options.pageSize,
        );
        if (options.page case final page?) controller.syncPage(page);
      }
      sync();
    }

    bind(_context.options);
    _context.onOptions(bind);
    _context.onDispose(() {
      _release?.cancel();
      detach?.call();
    });
  }

  final PrimitiveContext<SdkPaginationOptions, int> _context;
  late PaginationController _controller;
  PaginationController get controller => _controller;
  final _held = <PageAction, int>{};
  Timer? _release;

  int get page => controller.page;
  int get pageCount => controller.pageCount;
  bool get disabled => _context.options.disabled;
  List<int?> get range => paginationRange(
    page,
    pageCount,
    siblings: _context.options.siblings,
    boundaries: _context.options.boundaries,
  );

  bool setPage(int page) =>
      _context.mounted && !disabled && controller.setPage(page);

  PaginationLinkState _link(PageAction action, [int? number]) {
    final held = _held[action];
    final target = held ?? number ?? controller.target(action);
    final options = _context.options;
    final isDisabled =
        disabled || number == null && held == null && target == page;
    return (
      action: action,
      page: target,
      current: number == page,
      label: options.itemLabel(action, target),
      href: options.getHref?.call(target),
      disabled: isDisabled,
      press: () {
        if (!_context.mounted || isDisabled) return false;
        if (controller.page == target) return true;
        // A link keeps its address until the browser has followed it. A
        // button has no address to keep, so it steps from the current page.
        if (number == null && options.getHref != null) {
          _held[action] = target;
          _release?.cancel();
          _release = Timer(Duration.zero, () {
            _held.clear();
            if (_context.mounted) _context.notifyListeners();
          });
        }
        return controller.setPage(target, action: action);
      },
    );
  }

  Map<String, AgentMethod> _actions() => disabled
      ? const {}
      : {
          'setPage': (args) {
            if (args.length != 1) return false;
            final target = args.single;
            if (target is! num ||
                target != target.roundToDouble() ||
                target < 1 ||
                target > pageCount) {
              return false;
            }
            controller.setPage(target.toInt());
            return page == target;
          },
          ...controller.observationActions(),
        };
}

final paginationPrimitive =
    PrimitiveDefinition<
      SdkPaginationOptions,
      int,
      PaginationApi,
      PaginationParts
    >(
      name: 'pagination',
      schema: primitiveSchemas['pagination']!,
      initial: (options) =>
          options.controller?.page ?? options.page ?? options.defaultPage,
      api: PaginationApi._,
      observedKey: 'page',
      restore: (api, page) => api.setPage(page),
      agentActions: (_, api) => api._actions(),
      agentPlaces: (_, api) => api.disabled
          ? null
          : AgentPlaces.pages(
              page: api.page,
              pageCount: api.pageCount,
              read: () => api.page,
              setPage: api.setPage,
            ),
      parts: (context, api) => (
        root: PrimitiveSlot<void, PaginationRootState>(
          (_) => (
            page: api.page,
            pageCount: api.pageCount,
            range: api.range,
            disabled: api.disabled,
          ),
        ),
        list: PrimitiveSlot<void, PaginationListState>(
          (_) => (range: api.range),
        ),
        item: PrimitiveSlot<void, PaginationItemState>(
          (_) => (disabled: api.disabled),
        ),
        link: PrimitiveSlot<int, PaginationLinkState>(
          (page) => api._link(PageAction.page, page),
        ),
        previous: PrimitiveSlot<void, PaginationLinkState>(
          (_) => api._link(PageAction.previous),
        ),
        next: PrimitiveSlot<void, PaginationLinkState>(
          (_) => api._link(PageAction.next),
        ),
        first: PrimitiveSlot<void, PaginationLinkState>(
          (_) => api._link(PageAction.first),
        ),
        last: PrimitiveSlot<void, PaginationLinkState>(
          (_) => api._link(PageAction.last),
        ),
        ellipsis: PrimitiveSlot<void, PaginationEllipsisState>(
          (_) => (text: '…'),
        ),
      ),
    );
