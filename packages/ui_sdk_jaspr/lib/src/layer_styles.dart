/// The rule that keeps a hidden part hidden when a class sets its `display`.
/// It sits in the lowest cascade layer but is important, so it wins over
/// author classes the way the attribute means, and `hidden="until-found"`
/// keeps the browser's searchable hiding.
const hiddenPartsRule =
    '@layer ui-sdk { :where([data-slot][hidden]:not([hidden="until-found"])) '
    '{ display: none !important } }';

/// The rule that flips a mirrored icon in right-to-left text.
const mirrorRule =
    '@layer ui-sdk { :where([data-mirror][aria-hidden]) '
    '{ display: inline-block } '
    ':where([data-mirror][aria-hidden]:dir(rtl)) { scale: -1 1 } }';

/// A stylesheet to put first in the page's head, before the app's own styles.
///
/// It declares the `ui-sdk` cascade layer before every other layer, so app
/// styles and utilities win over ui-sdk's wherever the page puts them, and it
/// carries the rules server-rendered markup needs before the page hydrates:
/// closed content with `hidden` stays hidden when a class sets `display`, and
/// mirrored icons flip right to left.
///
/// ```dart
/// Document(head: [RawText('<style>$uiSdkLayerCss</style>'), ...])
/// ```
const uiSdkLayerCss = '''
@layer ui-sdk;

@layer ui-sdk {
  :where([data-slot][hidden]:not([hidden="until-found"])) {
    display: none !important;
  }

  :where([data-mirror][aria-hidden]) {
    display: inline-block;
  }

  :where([data-mirror][aria-hidden]:dir(rtl)) {
    scale: -1 1;
  }
}
''';
