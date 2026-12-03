import 'package:jaspr/jaspr.dart' show kIsWeb;
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

/// Auto-scroll the elements under a dragging pointer. Feed pointer moves to
/// [update] and call [stop] when the drag ends or its owner unmounts.
class SdkDragAutoScroller extends DragAutoScroller<web.Element> {
  SdkDragAutoScroller({
    super.edge,
    super.speed,
    super.inset,
    super.onScroll,
    this.ignore,
  });

  /// The dragged element or preview to look through during hit testing.
  final web.Element? Function()? ignore;
  web.Element? _last;

  @override
  void update(double x, double y) {
    if (kIsWeb) super.update(x, y);
  }

  @override
  void stop() {
    _last = null;
    super.stop();
  }

  @override
  int scheduleFrame(void Function() run) =>
      web.window.requestAnimationFrame(((num _) => run()).toJS);

  @override
  void cancelFrame(int frame) => web.window.cancelAnimationFrame(frame);

  web.Element? get _page =>
      web.document.scrollingElement ?? web.document.documentElement;

  @override
  Iterable<AutoScrollTarget<web.Element>> targetsAt(CanvasPoint point) sync* {
    final ignored = ignore?.call();
    final hits = web.document.elementsFromPoint(point.x, point.y).toDart;
    final hit = hits.where((el) => ignored?.contains(el) != true).firstOrNull;
    final last = _last;
    final retain =
        last != null &&
        last.isConnected &&
        (hit == null || hit != last && hit.contains(last));
    web.Element? el = retain ? last : hit;
    _last = null;
    bool allows(String overflow) =>
        overflow == 'auto' || overflow == 'scroll' || overflow == 'overlay';
    while (el != null) {
      final style = web.window.getComputedStyle(el);
      final x = allows(style.overflowX) && el.scrollWidth > el.clientWidth;
      final y = allows(style.overflowY) && el.scrollHeight > el.clientHeight;
      if (x || y) {
        _last ??= el;
        final box = el.getBoundingClientRect();
        yield (
          scroller: el,
          bounds: (
            left: box.left,
            right: box.right,
            top: box.top,
            bottom: box.bottom,
          ),
          horizontal: x,
          vertical: y,
        );
      }
      el = el.parentElement;
    }
    if (_page case final page?) {
      yield (
        scroller: page,
        bounds: (
          left: double.negativeInfinity,
          right: double.infinity,
          top: 0,
          bottom: web.window.innerHeight.toDouble(),
        ),
        horizontal: false,
        vertical: true,
      );
    }
  }

  @override
  CanvasPoint positionOf(web.Element scroller) => scroller == _page
      ? (x: web.window.scrollX, y: web.window.scrollY)
      : (x: scroller.scrollLeft, y: scroller.scrollTop);

  @override
  void scrollBy(web.Element scroller, double x, double y) {
    if (scroller == _page) {
      web.window.scrollBy(x.toJS, y);
    } else {
      if (x != 0) scroller.scrollLeft += x;
      if (y != 0) scroller.scrollTop += y;
    }
  }
}
