import 'dart:async';

import 'controller.dart';
import 'suggestion_reason.dart';

enum AsyncOptionsStatus { idle, loading, error }

class OptionsPage<T> {
  OptionsPage(Iterable<T> items, {this.hasMore = false})
    : items = List.unmodifiable(items);
  final List<T> items;
  final bool hasMore;
}

class OptionsRequest {
  OptionsRequest._(this.page);
  final int page;
  final _cancelled = Completer<void>();
  bool get cancelled => _cancelled.isCompleted;
  Future<void> get whenCancelled => _cancelled.future;
}

/// Debounced, paginated options. A superseded loader may finish without
/// affecting the collection, even when its transport cannot be cancelled.
class AsyncOptions<T> with ControllerNotifications {
  AsyncOptions(
    this.load, {
    this.debounce = const Duration(milliseconds: 200),
    this.minLength = 0,
    String query = '',
    bool immediate = false,
  }) : _query = query {
    if (minLength < 0 || debounce.isNegative) {
      throw ArgumentError('Invalid search limits');
    }
    if (immediate) unawaited(reload());
  }

  final FutureOr<OptionsPage<T>> Function(String, OptionsRequest) load;
  final Duration debounce;
  final int minLength;
  String _query;
  String get query => _query;
  List<T> _items = List.unmodifiable([]);
  List<T> get items => _items;
  var _status = AsyncOptionsStatus.idle;
  AsyncOptionsStatus get status => _status;
  Object? _error;
  Object? get error => _error;
  bool _hasMore = false;
  bool get hasMore => _hasMore;
  Timer? _timer;
  OptionsRequest? _request;
  int _page = -1;
  bool get hasLoaded => _page >= 0;

  void _abort() {
    _timer?.cancel();
    _timer = null;
    _request?._cancelled.complete();
    _request = null;
  }

  void _clear() {
    _items = List.unmodifiable([]);
    _hasMore = false;
    _page = -1;
    _error = null;
    _status = AsyncOptionsStatus.idle;
    notifyListeners();
  }

  /// Labels committed by a choice or dismissal restore the unfiltered list.
  void setQuery(
    String text, {
    bool composing = false,
    SuggestionReason? reason,
  }) {
    if (reason != null &&
        reason != SuggestionReason.input &&
        reason != SuggestionReason.imperative &&
        reason != SuggestionReason.navigate) {
      text = '';
    }
    if (composing || text == query && status == AsyncOptionsStatus.loading) {
      return;
    }
    _abort();
    _query = text;
    if (text.trim().length < minLength) {
      _clear();
      return;
    }
    _error = null;
    _status = AsyncOptionsStatus.loading;
    _timer = Timer(debounce, () {
      _timer = null;
      unawaited(_run(0));
    });
    notifyListeners();
  }

  Future<void> _run(int page) async {
    final current = _request = OptionsRequest._(page);
    final text = query;
    _page = page - 1;
    _status = AsyncOptionsStatus.loading;
    _error = null;
    notifyListeners();
    if (current.cancelled) return;
    try {
      final result = await load(text, current);
      if (current.cancelled) return;
      _items = page == 0
          ? result.items
          : List.unmodifiable([...items, ...result.items]);
      _hasMore = result.hasMore;
      _page = page;
      _status = AsyncOptionsStatus.idle;
    } catch (failure) {
      if (current.cancelled) return;
      _error = failure;
      _status = AsyncOptionsStatus.error;
    }
    _request = null;
    notifyListeners();
  }

  Future<void> reload() async {
    _abort();
    if (query.trim().length < minLength) {
      _clear();
      return;
    }
    await _run(0);
  }

  Future<void> loadMore() async {
    if (_hasMore && status != AsyncOptionsStatus.loading) await _run(_page + 1);
  }

  void cancel() {
    _abort();
    if (status == AsyncOptionsStatus.loading) {
      _status = AsyncOptionsStatus.idle;
      notifyListeners();
    }
  }
}

/// Status and pagination used by choice controllers when the app owns loading.
class ExternalOptionState {
  AsyncOptionsStatus status = AsyncOptionsStatus.idle;
  Object? error;
  FutureOr<void> Function()? _more;
  Future<void>? _pending;
  (Object, int)? _requestedPage;
  int _generation = 0;
  bool get hasMore => _more != null;

  bool sync(
    AsyncOptionsStatus next,
    Object? failure,
    FutureOr<void> Function()? more,
  ) {
    if (status == next && error == failure && _more == more) return false;
    status = next;
    error = failure;
    if (_more == null || more == null) _requestedPage = null;
    _more = more;
    _generation++;
    return true;
  }

  /// Text searched since the last ask, even one that comes back to it, starts
  /// over at a first page.
  void searched(Object search) {
    if (_requestedPage?.$1 != search) _requestedPage = null;
  }

  Future<void> loadMore((Object, int) page, void Function() onError) {
    if (_pending case final request?) return request;
    final load = _more;
    if (load == null ||
        status == AsyncOptionsStatus.loading ||
        (_requestedPage == page && status != AsyncOptionsStatus.error)) {
      return Future.value();
    }
    _requestedPage = page;
    final generation = _generation;
    return _pending = Future<void>.microtask(load)
        .then<void>(
          (_) {},
          onError: (Object failure, StackTrace _) {
            if (_generation != generation) return;
            status = AsyncOptionsStatus.error;
            error = failure;
            onError();
          },
        )
        .whenComplete(() => _pending = null);
  }
}
