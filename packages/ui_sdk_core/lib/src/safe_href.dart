const _refused = {'javascript', 'data', 'vbscript'};
final _scheme = RegExp(r'^([a-zA-Z][a-zA-Z0-9+.\-]*):');

/// [href] when it's safe as a link's address, and null otherwise.
///
/// Refuses `javascript`, `data` and `vbscript` addresses, which can run script
/// or carry a page of their own. Every other address passes: relative ones,
/// `https`, `mailto`, `sms` or an app's own scheme. The links of every
/// component go through this, so a refused one goes nowhere. Use it too where
/// your own code renders a link someone else supplied.
///
/// In Flutter, a component's `onNavigate` still gets the address as you gave
/// it, also one that this refuses. Check it there before you open it.
String? safeHref(String? href) {
  if (href == null) return null;
  // Browsers drop these characters before they read the scheme.
  final url = href
      .replaceAll(RegExp(r'[\t\n\r]'), '')
      .replaceFirst(RegExp(r'^[\x00-\x20]+'), '');
  final scheme = _scheme.firstMatch(url)?.group(1)!.toLowerCase();
  return _refused.contains(scheme) ? null : href;
}
