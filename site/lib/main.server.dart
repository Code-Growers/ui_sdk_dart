import 'package:jaspr/dom.dart';
import 'package:jaspr/server.dart';
import 'package:jaspr_content/components/callout.dart';
import 'package:jaspr_content/components/code_block.dart';
import 'package:jaspr_content/components/tabs.dart';
import 'package:jaspr_content/jaspr_content.dart';
import 'package:jaspr_content/theme.dart';

import 'components/page_footer.dart';
import 'components/site_header.dart';
import 'components/site_sidebar.dart';
import 'guides.dart';
import 'main.server.options.dart';
import 'site.dart';

void main() {
  Jaspr.initializeApp(options: defaultServerOptions);
  runApp(
    ContentApp.custom(
      loaders: [MemoryLoader(pages: guidePages('../docs'))],
      configResolver: PageConfig.all(
        dataLoaders: [
          const MemoryDataLoader({
            'site': {
              'base': basePath,
              'lang': 'en',
              'titleBase': 'UI SDK Dart',
            },
          }),
        ],
        parsers: [MarkdownParser()],
        extensions: [HeadingAnchorsExtension(), TableOfContentsExtension()],
        components: [
          CodeBlock(
            grammars: {
              // The highlighter only ships Dart, so other languages show as
              // plain text with the same block and copy button.
              for (final language in ['text', 'sh', 'yaml', 'json'])
                language: _plain,
            },
          ),
          Callout(),
          Tabs(),
        ],
        layouts: [
          DocsLayout(
            header: const SiteHeader(),
            sidebar: const SiteSidebar(),
            footer: const PageFooter(),
          ),
        ],
        theme: ContentTheme(
          font: const FontFamily.list([
            FontFamily('Geist'),
            FontFamilies.uiSansSerif,
            FontFamilies.systemUi,
            FontFamilies.sansSerif,
          ]),
          codeFont: const FontFamily.list([
            FontFamily('Geist Mono'),
            FontFamilies.uiMonospace,
            FontFamilies.monospace,
          ]),
          colors: [
            ColorToken(
              'primary',
              const Color('#000000'),
              dark: const Color('#ededed'),
            ),
            ColorToken(
              'background',
              const Color('#ffffff'),
              dark: const Color('#0a0a0a'),
            ),
            ColorToken(
              'text',
              const Color('#3f3f46'),
              dark: const Color('#a1a1aa'),
            ),
            ColorToken(
              'content-headings',
              const Color('#09090b'),
              dark: const Color('#fafafa'),
            ),
            ColorToken(
              'content-links',
              const Color('#09090b'),
              dark: const Color('#fafafa'),
            ),
            ColorToken(
              'content-bold',
              const Color('#09090b'),
              dark: const Color('#fafafa'),
            ),
            ColorToken(
              'content-code',
              const Color('#09090b'),
              dark: const Color('#fafafa'),
            ),
            ColorToken(
              'content-pre-bg',
              const Color('#0a0a0a'),
              dark: const Color('#111111'),
            ),
            ColorToken(
              'content-pre-code',
              const Color('#ededed'),
              dark: const Color('#e4e4e7'),
            ),
            ColorToken(
              'content-hr',
              const Color('#ebebeb'),
              dark: const Color('#1f1f1f'),
            ),
          ],
        ),
      ),
    ),
  );
}

const _plain =
    '{"name": "Plain text", "scopeName": "text.plain", "patterns": []}';
