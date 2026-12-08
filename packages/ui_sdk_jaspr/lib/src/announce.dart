import 'dart:async';

import 'package:jaspr/jaspr.dart' show kIsWeb;
import 'package:universal_web/web.dart' as web;

enum AnnouncePriority { polite, assertive }

web.HTMLElement _region(web.Document doc, AnnouncePriority priority) {
  final marker = priority == AnnouncePriority.polite ? '' : 'assertive';
  // Native modal dialogs make live regions elsewhere in the document inert.
  final host =
      doc.activeElement?.closest('dialog:modal') ??
      doc.querySelector('dialog:modal') ??
      doc.body!;
  final existing = host.querySelector(
    ':scope > [data-ui-sdk-announcer="$marker"]',
  );
  if (existing != null) return existing as web.HTMLElement;
  final node = doc.createElement('div') as web.HTMLElement;
  node
    ..setAttribute(
      'role',
      priority == AnnouncePriority.polite ? 'status' : 'alert',
    )
    ..setAttribute('aria-live', priority.name)
    ..setAttribute('aria-atomic', 'true')
    ..setAttribute('data-ui-sdk-announcer', marker);
  node.style.cssText = 'position:fixed;width:1px;height:1px;margin:-1px;padding:0;border:0;overflow:hidden;clip-path:inset(50%);white-space:nowrap';
  host.append(node);
  return node;
}

/// Mounts both live regions before the first message is requested.
void prepareAnnouncements(web.Document doc) {
  if (!kIsWeb || doc.body == null) return;
  for (final priority in AnnouncePriority.values) {
    _region(doc, priority);
  }
}

final _hearers = <void Function(String text)>{};

/// Hears each message as it's announced, until the returned function runs.
/// For tests, like the testing kit's mounts, that read what a screen reader
/// would be told.
void Function() listenToAnnouncements(void Function(String text) hear) {
  void listener(String text) => hear(text);
  _hearers.add(listener);
  return () => _hearers.remove(listener);
}

// Only regions with a scheduled update are held here.
final _pending = <web.HTMLElement, Timer>{};

/// Announces text in the given document. A newer message at the same priority
/// replaces one waiting to be read. Clearing first lets identical messages repeat.
void announce(
  String text, {
  AnnouncePriority priority = AnnouncePriority.polite,
  web.Document? document,
}) {
  if (!kIsWeb || text.isEmpty) return;
  for (final hear in _hearers.toList()) {
    hear(text);
  }
  final doc = document ?? web.document;
  if (doc.body == null) return;
  final region = _region(doc, priority);
  region.textContent = '';
  _pending.remove(region)?.cancel();
  _pending[region] = Timer(const Duration(milliseconds: 100), () {
    _pending.remove(region);
    if (!region.isConnected) return;
    region.textContent = text;
    _pending[region] = Timer(const Duration(seconds: 7), () {
      _pending.remove(region);
      region.textContent = '';
    });
  });
}
