import 'dart:io';

import 'package:jaspr_content/jaspr_content.dart';

import 'site.dart';

final _title = RegExp(r'^# .*\n+');
final _prompts = RegExp(
  r'<!-- agent-prompt:both -->\n### Jaspr\n\n(```text\n.*?\n```)\n\n'
  r'### Flutter\n\n(```text\n.*?\n```)\n<!-- /agent-prompt -->',
  dotAll: true,
);
final _marker = RegExp(r'<!-- /?agent-prompt(:\w+)? -->\n?');

/// Turns a guide in `docs/` into page content for the site.
///
/// The file's `# ` heading becomes the page title, links between guides point
/// at their routes, and the two setup prompts become Jaspr and Flutter tabs.
String guideContent(String markdown) {
  var text = markdown.replaceFirst(_title, '');
  text = text.replaceAllMapped(
    _prompts,
    (match) =>
        '<Tabs defaultValue="jaspr">\n'
        '<TabItem label="Jaspr" value="jaspr">\n\n${match[1]}\n\n</TabItem>\n'
        '<TabItem label="Flutter" value="flutter">\n\n${match[2]}\n\n</TabItem>\n'
        '</Tabs>',
  );
  text = text.replaceAll(_marker, '');
  for (final guide in guides) {
    text = text.replaceAll('](${guide.source}.md)', '](${href(guide.route)})');
  }
  return text;
}

/// Every guide as a page, read from [docs] (the repository's `docs/`).
List<MemoryPage> guidePages(String docs) => [
  for (final guide in guides)
    MemoryPage(
      path: guide.route == '/' ? 'index.md' : '${guide.route.substring(1)}.md',
      content: guideContent(
        File('$docs/${guide.source}.md').readAsStringSync(),
      ),
      initialData: {
        'page': {'title': guide.title, 'description': guide.lead},
      },
    ),
];
