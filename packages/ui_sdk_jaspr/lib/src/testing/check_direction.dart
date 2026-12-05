// Checks a component's horizontal arrows follow the reading direction: in
// right to left text, ArrowLeft does what ArrowRight does in left to right,
// with no provider, only `dir` on the page.
import 'dart:async';

import 'package:jaspr/jaspr.dart' show Component;
import 'package:universal_web/web.dart' as web;

import 'mount.dart';

/// What [checkDirection] found, every problem in one message.
class CheckDirectionError extends Error {
  CheckDirectionError(this.message);

  /// The whole message, like upstream's error message.
  final String message;

  @override
  String toString() => message;
}

typedef _Outcome = ({String focus, String state});

// Where focus is, by what it is and its value or text, so each mount's own
// ids don't count, and the state: what [state] reads and the changes the
// component's controls reported since [from]. Values named left and right,
// like an alignment's, are compared as they are.
_Outcome _outcome(MountedView view, Object? Function()? state, int from) {
  final focused = web.document.activeElement;
  final kind =
      focused?.getAttribute('data-slot') ??
      focused?.getAttribute('role') ??
      focused?.localName ??
      '';
  final key =
      focused?.getAttribute('data-value') ??
      (focused?.localName == 'input' ? focused?.getAttribute('value') : null) ??
      focused?.textContent?.trim() ??
      '';
  final changes = [
    for (final change in view.changes.skip(from))
      '${change.component}.${change.key}=${change.value}',
  ];
  return (
    focus: focused == null ? '' : '$kind $key',
    state: [if (state != null) '${state()}', ...changes].join(', '),
  );
}

Future<({_Outcome start, _Outcome end})> _press(
  Component Function() build,
  Object? Function()? state,
  String dir,
  String key,
) async {
  final html = web.document.documentElement!;
  final before = html.getAttribute('dir');
  html.setAttribute('dir', dir);
  try {
    final view = await mountView(build());
    try {
      await view.keys(['Tab']);
      final start = _outcome(view, state, view.changes.length);
      final from = view.changes.length;
      await view.keys([key]);
      return (start: start, end: _outcome(view, state, from));
    } finally {
      view.unmount();
    }
  } finally {
    if (before == null) {
      html.removeAttribute('dir');
    } else {
      html.setAttribute('dir', before);
    }
  }
}

// The page has one direction and one focus, so checks take turns.
Future<void> _running = Future.value();

/// Mounts the component [build] makes left to right and right to left, Tabs
/// into it, and presses each horizontal arrow, checking ArrowLeft in right to
/// left does what ArrowRight does in left to right, and the other way around:
/// where focus goes, what [state] reads, and the changes the component's
/// controls report. [build] makes a new component, with new controllers, for
/// each mount. Fails too when the arrows do nothing, since there's nothing to
/// check. Throws one [CheckDirectionError] that lists every problem.
///
/// ```dart
/// await checkDirection(() => SdkTabs(id: 'tabs', label: 'Settings', controller: TabsController(['a', 'b']), ...));
/// ```
Future<void> checkDirection(
  Component Function() build, {
  Object? Function()? state,
}) {
  final check = _running.then((_) => _compare(build, state));
  _running = check.then((_) {}, onError: (_) {});
  return check;
}

Future<void> _compare(
  Component Function() build,
  Object? Function()? state,
) async {
  final problems = <String>[];
  for (final (forward, mirrored) in [
    ('ArrowRight', 'ArrowLeft'),
    ('ArrowLeft', 'ArrowRight'),
  ]) {
    final ltr = await _press(build, state, 'ltr', forward);
    final rtl = await _press(build, state, 'rtl', mirrored);
    final moved =
        ltr.end.focus != ltr.start.focus || ltr.end.state != ltr.start.state;
    if (forward == 'ArrowRight' && !moved) {
      problems.add(
        "ArrowRight changes nothing left to right, so there's no direction to check",
      );
      break;
    }
    if (rtl.end.focus != ltr.end.focus) {
      problems.add(
        '$mirrored right to left focuses ${rtl.end.focus.isEmpty ? 'nothing' : rtl.end.focus}, where $forward left to right focuses ${ltr.end.focus.isEmpty ? 'nothing' : ltr.end.focus}',
      );
    }
    if (rtl.end.state != ltr.end.state) {
      problems.add(
        '$mirrored right to left leaves state ${rtl.end.state}, where $forward left to right leaves ${ltr.end.state}',
      );
    }
  }
  if (problems.isNotEmpty) {
    throw CheckDirectionError(
      'checkDirection found ${problems.length} problem${problems.length == 1 ? '' : 's'}:\n- ${problems.join('\n- ')}',
    );
  }
}
