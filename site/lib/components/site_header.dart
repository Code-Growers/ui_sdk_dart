import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_content/components/sidebar_toggle_button.dart';
import 'package:jaspr_content/components/theme_toggle.dart';

import '../site.dart';

/// The bar across the top: the site name, the package links and the theme.
class SiteHeader extends StatelessComponent {
  const SiteHeader({super.key});

  @override
  Component build(BuildContext context) {
    return Component.fragment([
      Document.head(
        children: [
          link(rel: 'preconnect', href: 'https://fonts.googleapis.com'),
          link(
            rel: 'preconnect',
            href: 'https://fonts.gstatic.com',
            attributes: {'crossorigin': ''},
          ),
          link(
            rel: 'stylesheet',
            href: 'https://fonts.googleapis.com/css2?family=Geist:wght@400;500;600;700&family=Geist+Mono:wght@400;500&display=swap',
          ),
          link(rel: 'icon', href: 'favicon.svg', type: 'image/svg+xml'),
          link(rel: 'stylesheet', href: 'site.css'),
        ],
      ),
      header(classes: 'site-header', [
        const SidebarToggleButton(),
        a(classes: 'site-title', href: href('/'), [
          span(
            classes: 'site-mark',
            attributes: {'aria-hidden': 'true'},
            [Component.text('▲')],
          ),
          span([Component.text('UI SDK Dart')]),
          span(classes: 'site-badge', [Component.text('Preview')]),
        ]),
        nav(
          classes: 'site-links',
          attributes: {'aria-label': 'Site'},
          [
            a(href: href('/'), [Component.text('Docs')]),
            a(href: 'api/core/', [Component.text('API')]),
            a(href: 'demo/', [Component.text('Demo')]),
            a(href: 'https://pub.dev/packages/ui_sdk_jaspr', [
              Component.text('pub.dev'),
            ]),
            a(href: repository, [Component.text('GitHub')]),
          ],
        ),
        const ThemeToggle(),
      ]),
    ]);
  }
}
