import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_content/jaspr_content.dart';

import '../site.dart';

/// Previous and next guides, and where to read or edit this page's source.
class PageFooter extends StatelessComponent {
  const PageFooter({super.key});

  @override
  Component build(BuildContext context) {
    final index = guides.indexWhere((guide) => guide.route == context.page.url);
    if (index < 0) return Component.fragment([]);
    final guide = guides[index];
    final previous = index > 0 ? guides[index - 1] : null;
    final next = index + 1 < guides.length ? guides[index + 1] : null;
    return div(classes: 'page-footer', [
      nav(
        classes: 'page-steps',
        attributes: {'aria-label': 'Guides'},
        [
          if (previous != null)
            a(classes: 'page-step previous', href: href(previous.route), [
              span([Component.text('Previous')]),
              strong([Component.text(previous.title)]),
            ])
          else
            span([]),
          if (next != null)
            a(classes: 'page-step next', href: href(next.route), [
              span([Component.text('Next')]),
              strong([Component.text(next.title)]),
            ]),
        ],
      ),
      p(classes: 'page-source', [
        a(href: '$repository/blob/main/docs/${guide.source}.md', [
          Component.text('View as Markdown'),
        ]),
        Component.text(' · '),
        a(href: '$repository/edit/main/docs/${guide.source}.md', [
          Component.text('Edit this page'),
        ]),
      ]),
    ]);
  }
}
