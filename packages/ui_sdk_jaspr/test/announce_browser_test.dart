@TestOn('browser')
library;

import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  test('announcements reach the active native modal', () async {
    final dialog = web.HTMLDialogElement();
    web.document.body!.append(dialog);
    addTearDown(() => dialog.remove());
    dialog.showModal();
    announce('Inside the dialog');
    await Future<void>.delayed(const Duration(milliseconds: 150));
    expect(
      dialog.querySelector('[role=status]')?.textContent,
      'Inside the dialog',
    );
    dialog.close();
  });

  test('live regions repeat and replace messages independently per document and priority', () async {
    final docs = [
      for (var i = 0; i < 2; i++)
        web.document.implementation.createHTMLDocument('Test'),
    ];
    final first = docs.first;
    prepareAnnouncements(first);
    prepareAnnouncements(first);
    expect(first.querySelectorAll('[data-ui-sdk-announcer]').length, 2);
    final polite = first.querySelector('[role=status]')!,
        urgent = first.querySelector('[role=alert]')!;
    expect(polite.getAttribute('aria-live'), 'polite');
    expect(urgent.getAttribute('aria-atomic'), 'true');
    announce('Superseded', document: first);
    announce('Loading', document: first);
    announce('Error', priority: AnnouncePriority.assertive, document: first);
    announce('Other', document: docs.last);
    expect(polite.textContent, '');
    await Future<void>.delayed(const Duration(milliseconds: 150));
    expect(polite.textContent, 'Loading');
    expect(urgent.textContent, 'Error');
    expect(docs.last.querySelector('[role=status]')!.textContent, 'Other');
    announce('Loading', document: first);
    expect(polite.textContent, '');
    await Future<void>.delayed(const Duration(milliseconds: 150));
    expect(polite.textContent, 'Loading');
  });
}
