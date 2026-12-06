import 'package:test/test.dart';
import 'package:ui_sdk_jaspr/src/layer_styles.dart';

/// Ports of upstream layer-css.test.ts: the stylesheet an app puts first
/// declares the layer and keeps in step with the rules ui-sdk adds at runtime.
String compact(String css) => css
    .replaceAll(RegExp(r'/\*[\s\S]*?\*/'), '')
    .replaceAll(RegExp(r'\s+'), ' ')
    .replaceAllMapped(RegExp(r'\s*([{}:;,])\s*'), (m) => m[1]!)
    .replaceAll(';}', '}')
    .trim();

/// The rules inside a style's `@layer ui-sdk { }` block.
String inner(String css) =>
    compact(css)
        .replaceFirstMapped(RegExp(r'^@layer ui-sdk\{(.*)\}$'), (m) => m[1]!);

void main() {
  test('layer.css declares the layer before any rule', () {
    expect(compact(uiSdkLayerCss).startsWith('@layer ui-sdk;'), isTrue);
  });

  test('layer.css holds the rules ui-sdk adds before markup hydrates', () {
    final css = compact(uiSdkLayerCss);
    for (final rule in [hiddenPartsRule, mirrorRule]) {
      expect(css, contains(inner(rule)));
    }
  });
}
