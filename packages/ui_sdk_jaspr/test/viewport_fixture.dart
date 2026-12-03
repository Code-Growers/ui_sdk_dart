import 'dart:js_interop';

import 'package:test/test.dart';
import 'package:universal_web/web.dart' as web;

@JS('Object.defineProperty')
external JSObject _define(JSObject obj, JSString key, JSObject descriptor);
@JS('Reflect.deleteProperty')
external bool _remove(JSObject obj, JSString key);

void Function(int, int, {double scale}) overrideVisualViewport() {
  final visual = web.window.visualViewport!, height = web.window.innerHeight;
  void measure(int covered, int offset, {double scale = 1}) {
    for (final entry in {
      'height': height - covered,
      'offsetTop': offset,
      'scale': scale,
    }.entries) {
      _define(
        visual,
        entry.key.toJS,
        {'configurable': true, 'value': entry.value}.jsify()! as JSObject,
      );
    }
    visual.dispatchEvent(web.Event('resize'));
  }

  addTearDown(() {
    for (final key in ['height', 'offsetTop', 'scale']) {
      _remove(visual, key.toJS);
    }
    visual.dispatchEvent(web.Event('resize'));
  });
  measure(0, 0);
  return measure;
}
