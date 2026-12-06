import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_content/jaspr_content.dart';

import '../site.dart';

/// The guides and reference links, with the current guide marked.
class SiteSidebar extends StatelessComponent {
  const SiteSidebar({super.key});

  @override
  Component build(BuildContext context) {
    final current = context.page.url;
    Component item(String text, String target, {bool active = false}) => li([
      a(
        href: target,
        classes: active ? 'active' : null,
        attributes: {if (active) 'aria-current': 'page'},
        [Component.text(text)],
      ),
    ]);

    return nav(
      classes: 'sidebar site-sidebar',
      attributes: {'aria-label': 'Documentation'},
      [
        div(classes: 'sidebar-group', [
          h3([Component.text('Overview')]),
          ul([
            for (final guide in guides.take(2))
              item(
                guide.title,
                href(guide.route),
                active: guide.route == current,
              ),
          ]),
        ]),
        div(classes: 'sidebar-group', [
          h3([Component.text('Guides')]),
          ul([
            for (final guide in guides.skip(2))
              item(
                guide.title,
                href(guide.route),
                active: guide.route == current,
              ),
          ]),
        ]),
        div(classes: 'sidebar-group', [
          h3([Component.text('Reference')]),
          ul([for (final (text, target) in reference) item(text, target)]),
        ]),
        div(classes: 'sidebar-group', [
          h3([Component.text('Project')]),
          ul([
            item('Coverage', '$repository/blob/main/COVERAGE.md'),
            item(
              'Upstream parity',
              '$repository/blob/main/docs/parity/README.md',
            ),
            item('Releases', '$repository/blob/main/docs/releasing.md'),
          ]),
        ]),
      ],
    );
  }
}
