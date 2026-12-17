import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

/// A keyboard highlight in an inline list can still be outside the window
/// after scrolling its own list. Leave automatic highlights alone.
void revealInWindow(web.HTMLElement row, web.HTMLElement list) {
  final doc = row.ownerDocument;
  final active = doc?.activeElement;
  final view = doc?.defaultView;
  if (view == null || active == null) return;
  final controls = active.getAttribute('aria-controls')?.split(RegExp(r'\s+'));
  if (!list.contains(active) &&
      (list.id.isEmpty || controls?.contains(list.id) != true)) {
    return;
  }
  final box = row.getBoundingClientRect();
  if (box.top < 0 || box.bottom > view.innerHeight) {
    row.scrollIntoView(
      web.ScrollIntoViewOptions(block: 'nearest', inline: 'nearest'),
    );
  }
}

/// Reveal a row in its nearest scrolling list ancestor, stopping at the list boundary.
void revealListOption(
  web.HTMLElement row,
  web.HTMLElement root, {
  bool horizontal = false,
}) {
  for (var el = row.parentElement; el != null; el = el.parentElement) {
    final style = web.window.getComputedStyle(el);
    final overflow = horizontal ? style.overflowX : style.overflowY;
    final viewport = horizontal ? el.clientWidth : el.clientHeight;
    final extent = horizontal ? el.scrollWidth : el.scrollHeight;
    if (el.isA<web.HTMLElement>() &&
        (overflow == 'auto' || overflow == 'scroll') &&
        extent > viewport) {
      final owner = el as web.HTMLElement;
      final box = owner.getBoundingClientRect(),
          item = row.getBoundingClientRect();
      final size = horizontal ? box.width : box.height;
      if (size <= 0) return;
      final layout = horizontal ? owner.offsetWidth : owner.offsetHeight;
      final scale = layout > 0 && (layout - size).abs() > 0.5
          ? layout / size
          : 1.0;
      final start = horizontal
          ? (item.left - box.left) * scale - owner.clientLeft
          : (item.top - box.top) * scale - owner.clientTop;
      final length = horizontal ? row.offsetWidth : row.offsetHeight;
      double padding(String value) =>
          double.tryParse(value.replaceAll('px', '')) ?? 0;
      final before = padding(
        horizontal ? style.scrollPaddingLeft : style.scrollPaddingTop,
      );
      final after = padding(
        horizontal ? style.scrollPaddingRight : style.scrollPaddingBottom,
      );
      final delta = start < before
          ? start - before
          : start + length + after > viewport
          ? start + length + after - viewport
          : 0.0;
      final rtl = horizontal && style.direction == 'rtl';
      final limit = (extent - viewport).toDouble();
      final offset = horizontal ? owner.scrollLeft : owner.scrollTop;
      final next = (offset + delta).clamp(
        rtl ? -limit : 0.0,
        rtl ? 0.0 : limit,
      );
      if (offset != next) {
        if (horizontal) {
          owner.scrollLeft = next;
        } else {
          owner.scrollTop = next;
        }
      }
      return;
    }
    if (el == root) return;
  }
}
