@TestOn('vm')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/server_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

void main() {
  for (final (href, kept) in [
    ('/reports', true),
    ('#part', true),
    ('https://example.com', true),
    ('mailto:ada@example.com', true),
    ('tel:+123', true),
    ('sms:+123', true),
    ('my-app://reports/1', true),
    ('javascript:void(0)', false),
    ('data:text/html,a', false),
    ('vbscript:a', false),
  ]) {
    testServer('every component checks its links: $href', (tester) async {
      final toaster = Toaster()
        ..show(
          'Saved',
          persistent: true,
          action: ToastAction('Open', href: href),
        );
      tester.pumpComponent(
        div([
          SdkTabs(
            id: 'tabs',
            label: 'Tabs',
            controller: TabsController(['a']),
            tabHref: (_) => href,
            tabLabel: (v) => v,
            panel: (v) => .text(v),
          ),
          SdkPagination(
            controller: PaginationController(pageCount: 3),
            getHref: (_) => href,
          ),
          SdkMenuTrigger(
            id: 'menu-trigger',
            menuId: 'menu',
            tag: 'a',
            href: href,
            controller: SdkMenuController(const []),
            child: .text('Menu'),
          ),
          SdkNavigationMenu(
            id: 'nav',
            label: 'Site',
            controller: NavigationMenuController([
              NavigationItem('item', 'Item', href: href),
              NavigationItem(
                'panel',
                'Panel',
                links: [NavigationLink('link', 'Link', href)],
              ),
            ], initial: 'panel'),
          ),
          SdkHoverCard<void>(
            id: 'card',
            trigger: 'Card',
            href: href,
            controller: HoverCardController<void>(),
            content: (_) => .text('More'),
          ),
          SdkPopoverTrigger<void, void>(
            id: 'popover-trigger',
            popoverId: 'popover',
            href: href,
            controller: PopoverController<void, void>(),
            child: .text('Popover'),
          ),
          SdkToolbar(
            id: 'toolbar',
            label: 'Tools',
            controller: ToolbarController([
              ToolbarItem.link('link', 'Link', href: href),
            ]),
          ),
          SdkToastRegion(id: 'toasts', toaster: toaster),
        ]),
      );
      final document = (await tester.request('/')).document!;
      final links = document.querySelectorAll('[href]');
      if (!kept) {
        expect(links, isEmpty);
        expect(document.getElementById('menu-trigger'), isNotNull);
        return;
      }
      expect(links.map((e) => e.attributes['href']).toSet(), {href});
      for (final text in [
        'a',
        '2',
        'Menu',
        'Item',
        'Card',
        'Popover',
        'Link',
        'Open',
      ]) {
        expect(links.map((e) => e.text.trim()), contains(text));
      }
    });
  }
}
