@TestOn('vm')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/server_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

// Ports of upstream create-popup.test.ts "renders on the server from state
// alone" (the link preview and the popover-preset cases), on our Hover Card
// and Popover.
void main() {
  group('a link preview on the hoverCard preset', () {
    testServer('renders on the server from state alone', (tester) async {
      Component card(String id, {bool open = false}) => SdkHoverCard<void>(
        id: id,
        trigger: 'Popups',
        href: '/popups',
        controller: HoverCardController<void>(initialOpen: open),
        content: (_) => .text('How popups work.'),
      );
      tester.pumpComponent(div([card('closed'), card('open', open: true)]));
      final document = (await tester.request('/')).document!;
      expect(document.getElementById('closed-trigger'), isNotNull);
      // Jaspr keeps an empty, unshown popover shell where upstream renders
      // nothing: the closed card's content isn't there.
      final closed = document.getElementById('closed')!;
      expect(closed.attributes.containsKey('data-closed'), isTrue);
      expect(closed.text, isEmpty);
      final open = document.getElementById('open')!;
      expect(open.attributes['data-slot'], 'hover-card-content');
      expect(open.text, 'How popups work.');
      expect(open.attributes['role'], isNull);
    });
  });

  group('a popover on the popover preset', () {
    testServer('renders on the server from state alone', (tester) async {
      tester.pumpComponent(
        SdkPopover<void, void>(
          id: 'share',
          label: 'Share',
          title: 'Share',
          trigger: 'Share',
          modal: true,
          controller: PopoverController<void, void>(initialOpen: true),
          content: (_) => button([.text('Copy link')]),
        ),
      );
      final document = (await tester.request('/')).document!;
      final content = document.getElementById('share')!;
      expect(content.attributes['role'], 'dialog');
      expect(content.attributes['aria-labelledby'], 'share-title');
      expect(document.getElementById('share-title'), isNotNull);
    });
  });

  // popover.test.ts
  testServer(
    "the trigger's shortcut reaches it as aria-keyshortcuts, in neutral names until the client binds",
    (tester) async {
      tester.pumpComponent(
        SdkPopover<void, void>(
          id: 'p',
          label: 'Info',
          trigger: 'Info',
          triggerShortcut: 'mod+i',
          controller: PopoverController<void, void>(),
          content: (_) => div([]),
        ),
      );
      final document = (await tester.request('/')).document!;
      expect(
        document.getElementById('p-trigger')!.attributes['aria-keyshortcuts'],
        'Control+I',
      );
    },
  );
}
