@TestOn('browser')
library;

import 'package:test/test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

/// The layer stylesheet, put first in the head, lets the app's own layers win
/// over ui-sdk rules added later and keeps a hidden part hidden before
/// hydration when a class sets its `display`.
void main() {
  test('app layers win over ui-sdk and hidden parts stay hidden', () {
    void sheet(String css) {
      final style = web.HTMLStyleElement()..textContent = css;
      web.document.head!.append(style);
      addTearDown(() => style.remove());
    }

    sheet(uiSdkLayerCss);
    sheet(
      '@layer app { .layer-probe { display: flex; color: rgb(255, 0, 0) } }',
    );
    // A ui-sdk rule written after the app's still loses to it.
    sheet('@layer ui-sdk { .layer-probe { color: rgb(0, 0, 255) } }');
    final shown = web.HTMLDivElement()..className = 'layer-probe';
    final hidden = web.HTMLDivElement()
      ..className = 'layer-probe'
      ..setAttribute('data-slot', 'panel')
      ..hidden = true.toJS;
    web.document.body!
      ..append(shown)
      ..append(hidden);
    addTearDown(() {
      shown.remove();
      hidden.remove();
    });
    expect(web.window.getComputedStyle(shown).color, 'rgb(255, 0, 0)');
    expect(web.window.getComputedStyle(shown).display, 'flex');
    expect(web.window.getComputedStyle(hidden).display, 'none');
  });
}
