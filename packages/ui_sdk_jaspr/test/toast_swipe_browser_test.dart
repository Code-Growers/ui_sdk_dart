@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

import 'remount.dart';

// Ported from upstream packages/core/test/toast-swipe.test.ts and the swipe
// cases of toast.test.ts, through the Jaspr toast region.

web.PointerEvent pointer(
  String type,
  double x,
  double y, {
  int id = 1,
  String kind = 'touch',
}) => web.PointerEvent(
  type,
  web.PointerEventInit(
    clientX: x.round(),
    clientY: y.round(),
    pointerId: id,
    pointerType: kind,
    isPrimary: id == 1,
    button: 0,
    buttons: type == 'pointerup' ? 0 : 1,
    bubbles: true,
  ),
);

Future<web.HTMLElement> mount(
  ClientTester tester, {
  ToastAlign align = ToastAlign.end,
  String css = '',
}) async {
  final q = Toaster()..show('Saved', persistent: true);
  tester.remount(
    div([
      Component.element(tag: 'style', children: [Component.text(css)]),
      SdkToastRegion(id: 'swipes', toaster: q, align: align),
    ]),
  );
  await pumpEventQueue();
  return web.document.querySelector('#swipes [data-toast]')! as web.HTMLElement;
}

void main() {
  testClient(
    "a second finger can't start another swipe of a toast while one swipes it",
    (tester) async {
      final el = await mount(tester);
      final box = el.getBoundingClientRect();
      final x = box.left + 4, y = box.top + 4;
      el.dispatchEvent(pointer('pointerdown', x, y));
      el.dispatchEvent(pointer('pointermove', x, y + 20));
      el.dispatchEvent(pointer('pointermove', x, y + 30));
      final offset = el.style.getPropertyValue('--toast-swipe-y');
      expect(offset, '30px');
      el.dispatchEvent(pointer('pointerdown', x, y, id: 2));
      el.dispatchEvent(pointer('pointermove', x, y + 60, id: 2));
      el.dispatchEvent(pointer('pointermove', x, y + 90, id: 2));
      expect(el.style.getPropertyValue('--toast-swipe-y'), offset);
      el.dispatchEvent(pointer('pointerup', x, y + 30));
    },
  );

  testClient(
    'a press becomes a swipe past a few pixels, on an axis with a direction',
    (tester) async {
      final el = await mount(tester, align: ToastAlign.center);
      final box = el.getBoundingClientRect();
      final x = box.left + 4, y = box.top + 4;
      el.dispatchEvent(pointer('pointerdown', x, y));
      el.dispatchEvent(pointer('pointermove', x + 3, y + 2));
      expect(el.hasAttribute('data-swiping'), isFalse);
      // A centered toast has no horizontal direction, so it stays a press.
      el.dispatchEvent(pointer('pointermove', x + 20, y + 2));
      el.dispatchEvent(pointer('pointermove', x + 20, y + 40));
      expect(el.hasAttribute('data-swiping'), isFalse);
      el.dispatchEvent(pointer('pointerup', x + 20, y + 40));
      final down = await mount(tester);
      final b = down.getBoundingClientRect();
      down.dispatchEvent(pointer('pointerdown', b.left + 4, b.top + 4));
      down.dispatchEvent(pointer('pointermove', b.left + 4, b.top + 24));
      expect(down.hasAttribute('data-swiping'), isTrue);
      expect(down.style.getPropertyValue('--toast-swipe-x'), '0px');
      down.dispatchEvent(pointer('pointerup', b.left + 4, b.top + 24));
    },
  );

  testClient('movement toward a direction is free, and against it resists', (
    tester,
  ) async {
    final el = await mount(tester);
    final box = el.getBoundingClientRect();
    final x = box.left + 4, y = box.top + 60;
    el.dispatchEvent(pointer('pointerdown', x, y));
    el.dispatchEvent(pointer('pointermove', x, y - 50));
    final against = double.parse(
      el.style.getPropertyValue('--toast-swipe-y').replaceAll('px', ''),
    );
    expect(against, lessThan(0));
    expect(against, greaterThan(-15));
    el.dispatchEvent(pointer('pointerup', x, y - 50));
  });

  for (final (name, userSelect, swipes) in [
    ("swipes a toast from text that can't be selected", 'none', true),
    ('leaves text that can be selected to select', 'text', false),
  ]) {
    testClient('a mouse drag $name', (tester) async {
      final el = await mount(
        tester,
        css: '#swipes [data-toast]{user-select:$userSelect}',
      );
      final title =
          web.document.getElementById('${el.id}-title')! as web.HTMLElement;
      final text = web.document.createRange()
        ..selectNodeContents(title.firstChild!);
      final rect = text.getBoundingClientRect();
      final x = rect.left + rect.width / 2, y = rect.top + rect.height / 2;
      title.dispatchEvent(pointer('pointerdown', x, y, kind: 'mouse'));
      el.dispatchEvent(pointer('pointermove', x, y + 20, kind: 'mouse'));
      el.dispatchEvent(pointer('pointermove', x, y + 30, kind: 'mouse'));
      expect(el.hasAttribute('data-swiping'), swipes);
      el.dispatchEvent(pointer('pointerup', x, y + 30, kind: 'mouse'));
    });
  }
}
