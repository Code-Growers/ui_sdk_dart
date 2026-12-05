import 'package:jaspr/jaspr.dart' show kIsWeb;
import 'package:universal_web/web.dart' as web;

/// Whether [el] lays out right to left, from its computed direction. False on
/// the server.
bool isRtl(web.Element? el) =>
    el != null && kIsWeb && web.window.getComputedStyle(el).direction == 'rtl';

/// Whether the browser has the top layer (the popover attribute), which keeps
/// popups above everything without portals. False on the server.
bool supportsTopLayer() {
  if (!kIsWeb) return false;
  // Where the popover attribute is known, a set one reflects as `auto`.
  final probe = web.document.createElement('div') as web.HTMLElement
    ..setAttribute('popover', '');
  return probe.popover != null;
}

/// The platform shortcuts and their labels follow.
enum ShortcutPlatform { apple, other }

ShortcutPlatform? _platform;

/// Overrides platform detection for shortcuts and their labels, like in tests
/// or on the server. Null goes back to detecting it.
void setPlatform(ShortcutPlatform? platform) => _platform = platform;

/// Whether shortcuts use Apple's keys: Cmd for `mod`, and its glyphs in
/// labels. From [setPlatform], else the browser's platform; false on the
/// server.
bool isApple() =>
    _platform == ShortcutPlatform.apple ||
    (_platform == null &&
        kIsWeb &&
        RegExp('Mac|iPod|iPad|iPhone').hasMatch(web.window.navigator.platform));
