/// Where the site is served and what it lists, shared by its components.
library;

/// The path GitHub Pages serves the site under.
const basePath = '/ui_sdk_dart/';

const repository = 'https://github.com/Code-Growers/ui_sdk_dart';

/// A guide read from `docs/` at build time.
typedef Guide = ({String source, String route, String title, String lead});

/// The guides in reading order. Previous and next links follow this order.
const guides = <Guide>[
  (
    source: 'get-started',
    route: '/',
    title: 'Get Started',
    lead: 'Install UI SDK Dart in a Jaspr or Flutter app, or let your coding agent do it.',
  ),
  (
    source: 'install-with-an-agent',
    route: '/install-with-an-agent',
    title: 'Install with an Agent',
    lead:
        'Hand setup to your coding agent and add the ui-sdk-core-agent skill.',
  ),
  (
    source: 'connect-an-agent',
    route: '/connect-an-agent',
    title: 'Connect an Agent',
    lead:
        'Expose discovery, reveal paths and typed actions to a running agent.',
  ),
  (
    source: 'renderer-differences',
    route: '/renderer-differences',
    title: 'Renderer Differences',
    lead: 'Where Jaspr and Flutter behave differently on purpose.',
  ),
];

/// Links into the parts of the site that are not guides.
const reference = <(String, String)>[
  ('Core API', 'api/core/'),
  ('Jaspr API', 'api/jaspr/'),
  ('Flutter API', 'api/flutter/'),
  ('Jaspr demo', 'demo/'),
  ('llms.txt', 'llms.txt'),
];

/// A route as a link relative to [basePath], which the page's `<base>` sets.
String href(String route) => route == '/' ? './' : route.substring(1);
