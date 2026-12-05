@TestOn('browser')
library;

import 'package:test/test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  test('a pointer kind reads the page media features', () {
    final view = webMediaView();
    expect(webMediaView(), same(view));
    final kind = PointerKind(view: view);
    final state = kind.get();
    final fine = web.window.matchMedia('(pointer: fine)').matches;
    final coarse = web.window.matchMedia('(pointer: coarse)').matches;
    expect(
      state.pointer,
      fine
          ? PointerPrecision.fine
          : coarse
          ? PointerPrecision.coarse
          : isNot(PointerPrecision.fine),
    );
    final stop = kind.subscribe((_) {});
    stop();
  });
}
