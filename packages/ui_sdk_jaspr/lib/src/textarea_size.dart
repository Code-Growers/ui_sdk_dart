import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

@JS('Object.getOwnPropertyDescriptor')
external _Descriptor? _descriptor(JSObject target, String property);
@JS('Object.getPrototypeOf')
external JSObject _prototype(JSObject target);
@JS('Object.defineProperty')
external void _define(JSObject target, String property, _Descriptor descriptor);
@JS('Reflect.deleteProperty')
external bool _delete(JSObject target, String property);

extension type _Descriptor._(JSObject _) implements JSObject {
  external factory _Descriptor({
    bool configurable,
    bool enumerable,
    JSFunction get,
    JSFunction set,
  });
  external bool get configurable;
  external bool get enumerable;
  @JS('get')
  external JSFunction? get reader;
  @JS('set')
  external JSFunction? get writer;
}

/// A direct assignment to a textarea's value does not dispatch an input event.
void Function() _watchWrites(
  web.HTMLTextAreaElement area,
  void Function() fit,
) {
  final own = _descriptor(area, 'value');
  final base = own ?? _descriptor(_prototype(area), 'value');
  final read = base?.reader, write = base?.writer;
  if (read == null || write == null || own?.configurable == false) return () {};
  bool active = true;
  final setter = ((JSAny? value) {
    write.callAsFunction(area, value);
    if (active) fit();
  }).toJS;
  _define(
    area,
    'value',
    _Descriptor(
      configurable: true,
      enumerable: base!.enumerable,
      get: read,
      set: setter,
    ),
  );
  return () {
    active = false;
    if (_descriptor(area, 'value')?.writer != setter) return;
    if (own == null) {
      _delete(area, 'value');
    } else {
      _define(area, 'value', own);
    }
  };
}

/// Measures wrapped lines in browsers without CSS field-sizing support.
class MeasuredTextarea {
  MeasuredTextarea(this.area) {
    fit();
    unwatch = _watchWrites(area, fit);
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
