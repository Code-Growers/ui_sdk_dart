@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

/// Upstream sheet effects write `--drawer-progress`, `--drawer-dim` and
/// `--drawer-expand` on a drawer and `--drawer-stack` on each drawer it opened
/// inside: the depth, with the moving drawer's progress as the fraction.
double? _var(String id, String name) => double.tryParse(
  (web.document.getElementById(id)! as web.HTMLElement).style.getPropertyValue(
    name,
  ),
);

Future<void> _until(bool Function() done) async {
  for (var i = 0; i < 150 && !done(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 16));
  }
}

void main() {
  testClient('a drawer opened inside another moves its --drawer-stack', (
    tester,
  ) async {
    const half = DrawerSnap.pixels(100), full = DrawerSnap.pixels(200);
    final outer = DrawerController<void, void>(modal: false);
    final inner = DrawerController<void, void>(
      modal: false,
      points: const [half, full],
      initial: half,
    );
    final innermost = DrawerController<void, void>(modal: false);
    tester.pumpComponent(
      SdkDrawer<void, void>(
        id: 'outer',
        title: 'Files',
        controller: outer,
        content: (_) => div([
          SdkDrawer<void, void>(
            id: 'inner',
            title: 'More',
            controller: inner,
            content: (_) => div(
              attributes: {'style': 'height:300px'},
              [
                SdkDrawer<void, void>(
                  id: 'innermost',
                  title: 'Even more',
                  controller: innermost,
                  content: (_) => span([.text('Deep')]),
                ),
              ],
            ),
          ),
        ]),
      ),
    );
    outer.open();
    await _until(() => _var('outer', '--drawer-progress') == 1.0);
    expect(_var('outer', '--drawer-progress'), 1.0);
    expect(_var('outer', '--drawer-stack'), 0.0);

    inner.open();
    await _until(() => _var('outer', '--drawer-stack') == 0.5);
    expect(_var('inner', '--drawer-progress'), 0.5);
    expect(_var('outer', '--drawer-stack'), 0.5);

    inner.setSnap(full);
    await _until(() => _var('outer', '--drawer-stack') == 1.0);
    expect(_var('outer', '--drawer-stack'), 1.0);
    expect(_var('inner', '--drawer-stack'), 0.0);

    innermost.open();
    await _until(() => _var('outer', '--drawer-stack') == 2.0);
    expect(_var('inner', '--drawer-stack'), 1.0);
    expect(_var('outer', '--drawer-stack'), 2.0);

    innermost.close();
    inner.close();
    await _until(() => _var('outer', '--drawer-stack') == 0.0);
    expect(_var('outer', '--drawer-stack'), 0.0);
  });
}
