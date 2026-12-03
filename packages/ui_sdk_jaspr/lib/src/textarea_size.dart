import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

import 'text_value_writes.dart';

/// Measures wrapped lines in browsers without CSS field-sizing support.
class MeasuredTextarea {
  MeasuredTextarea(this.area) {
    fit();
    unwatch = watchTextWrites(area, fit);
    observer = web.ResizeObserver(
      ((JSArray<web.ResizeObserverEntry> entries) {
        final next = entries.toDart.first.contentRect.width;
        if (next != width) {
          width = next;
          fit();
        }
      }).toJS,
    )..observe(area);
  }

  final web.HTMLTextAreaElement area;
  late final void Function() unwatch;
  late final web.ResizeObserver observer;
  String? written;
  String authored = '';
  double? width;

  void fit() {
    final style = area.style;
    if (style.height != written) authored = style.height;
    style.height = '0px';
    final css = web.window.getComputedStyle(area);
    double pixels(String value) =>
        double.tryParse(value.replaceFirst('px', '')) ?? 0;
    final adjustment = css.boxSizing == 'border-box'
        ? pixels(css.borderTopWidth) + pixels(css.borderBottomWidth)
        : -pixels(css.paddingTop) - pixels(css.paddingBottom);
    style.height = '${area.scrollHeight + adjustment}px';
    written = style.height;
  }

  void dispose() {
    observer.disconnect();
    unwatch();
    if (area.style.height == written) area.style.height = authored;
  }
}
