// Dart adaptation of vercel-labs/ui pagination-range.ts, revision 3fe7192.
import 'dart:math' as math;
import 'change_request.dart';
import 'controller.dart';
import 'observation.dart';

enum PageAction { first, previous, page, next, last, imperative }

class PageChange extends ValueChange<int, PageAction> {
  PageChange(super.value, super.reason);
  int get page => value;
  PageAction get action => reason;
}

/// A null entry represents a gap of two or more hidden pages.
List<int?> paginationRange(
  int page,
  int pageCount, {
  int siblings = 1,
  int boundaries = 1,
}) {
  if (pageCount < 1) return const [];
  final ends = math.max(0, boundaries);
  final side = math.max(0, siblings);
  final current = page.clamp(1, pageCount);
  if (pageCount <= 2 * (ends + side) + 3) {
    return [for (var i = 1; i <= pageCount; i++) i];
  }
  final start = (current - side).clamp(
    ends + 2,
    pageCount - ends - 1 - 2 * side,
  );
  final end = start + 2 * side;
  return [
    for (var i = 1; i <= ends; i++) i,
    if (start == ends + 2) ends + 1 else null,
    for (var i = start; i <= end; i++) i,
    if (end == pageCount - ends - 1) pageCount - ends else null,
    for (var i = pageCount - ends + 1; i <= pageCount; i++) i,
  ];
}

class PaginationController with ControllerNotifications {
  PaginationController({
    int? pageCount,
    int total = 0,
    int pageSize = 10,
    int initial = 1,
    this.onPageChange,
    this.controlled = false,
  }) : _pageCount = _count(pageCount, total, pageSize),
       _page = initial;
  final bool controlled;
  int _pageCount;
  int get pageCount => _pageCount;
  static int _count(int? pageCount, int total, int pageSize) => math.max(
    1,
    pageCount ?? (pageSize > 0 && total > 0 ? 1 + (total - 1) ~/ pageSize : 1),
  );

  void updateCount({int? pageCount, int total = 0, int pageSize = 10}) {
    final count = _count(pageCount, total, pageSize);
    if (count == _pageCount) return;
    _pageCount = count;
    notifyListeners();
  }

  void syncPage(int value) {
    _changeRequest.sync(() {
      _latest.clear();
      if (_page == value) return;
      _page = value;
      notifyListeners();
    });
  }

  final void Function(PageChange)? onPageChange;
  final _changeRequest = ChangeRequest();
  int _page;
  int get page => _page.clamp(1, pageCount);
  late final _latest = LatestValue<int>(() => _page);
  int get _latestPage => _latest.value.clamp(1, pageCount);
  int target(PageAction action) => _target(action, page);
  int _target(PageAction action, int from) => switch (action) {
    PageAction.first => 1,
    PageAction.last => pageCount,
    PageAction.previous => math.max(1, from - 1),
    PageAction.next => math.min(pageCount, from + 1),
    _ => from,
  };
  bool setPage(int value, {PageAction action = PageAction.imperative}) {
    final next = value.clamp(1, pageCount);
    if (next == _latestPage) return false;
    final change = PageChange(next, action);
    return _changeRequest.run(
      () {
        onPageChange?.call(change);
        return !change.cancelled;
      },
      () {
        if (controlled) {
          _latest.ask(next);
        } else {
          syncPage(next);
        }
      },
    );
  }

  Map<String, AgentMethod> observationActions() => {
    for (final action in [
      PageAction.next,
      PageAction.previous,
      PageAction.first,
      PageAction.last,
    ])
      action.name: agentCommand(
        () => page,
        () => setPage(_target(action, _latestPage)),
      ),
  };

  bool next() => setPage(_target(PageAction.next, _latestPage));
  bool previous() => setPage(_target(PageAction.previous, _latestPage));
  bool first() => setPage(1);
  bool last() => setPage(pageCount);
}

String defaultPageLabel(PageAction action, int page) => switch (action) {
  PageAction.first => 'First page',
  PageAction.last => 'Last page',
  PageAction.previous => 'Previous page',
  PageAction.next => 'Next page',
  _ => 'Page $page',
};
