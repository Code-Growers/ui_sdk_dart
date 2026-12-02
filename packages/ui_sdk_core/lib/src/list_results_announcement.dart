import 'dart:async';

/// Search state supplied to an app's localizable announcement formatter.
typedef ListResultsAnnouncement = ({String query, int count, bool loading});

String describeListResults(ListResultsAnnouncement announcement) {
  if (announcement.loading) return 'Loading';
  return switch (announcement.count) {
    0 => 'No results',
    1 => '1 result',
    final count => '$count results',
  };
}

/// Announces a search after typing pauses, and reports completion after an
/// announced loading state. An empty search or a closed surface clears it.
class ListResultsAnnouncer {
  ListResultsAnnouncer(this.onMessage);

  final void Function(String message) onMessage;
  Timer? _timer;
  ListResultsAnnouncement? _previous;
  bool _announcedLoading = false;
  String _message = '';

  void update(
    ListResultsAnnouncement? snapshot, {
    String? Function(ListResultsAnnouncement)? describe,
    bool hasEmptyPart = false,
  }) {
    final previous = _previous;
    _previous = snapshot;
    if (snapshot == null ||
        snapshot.query.trim().isEmpty ||
        hasEmptyPart && !snapshot.loading && snapshot.count == 0) {
      // The visible empty region announces the author’s message. Clearing the
      // previous snapshot also lets the count resume if that part is removed.
      _previous = null;
      _timer?.cancel();
      _timer = null;
      _announcedLoading = false;
      _setMessage('');
      return;
    }
    final queryChanged = snapshot.query != previous?.query;
    final resultsArrived =
        previous?.loading == true && !snapshot.loading && _announcedLoading;
    if (!queryChanged && !resultsArrived) return;
    if (queryChanged) _announcedLoading = false;
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 500), () {
      _timer = null;
      final current = _previous;
      if (current == null) return;
      final text = (describe ?? describeListResults)(current) ?? '';
      _announcedLoading = current.loading && text.isNotEmpty;
      _setMessage(text);
    });
    // Clearing a prior result lets assistive technology hear the same count
    // again after a different query.
    if (queryChanged) _setMessage('');
  }

  void _setMessage(String text) {
    if (_message == text) return;
    _message = text;
    onMessage(text);
  }

  void dispose() => _timer?.cancel();
}
