@TestOn('browser')
library;

import 'package:test/test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

/// Ports of the pinned upstream rebuilt-blocks.test.ts `bindDragPreview`
/// cases about named groups in the copy.

web.HTMLElement _box(String html) {
  final el = web.HTMLDivElement()
    ..style.width = '100px'
    ..style.height = '40px'
    ..innerHTML = html.toJS;
  web.document.body!.append(el);
  addTearDown(() => el.remove());
  return el;
}

web.HTMLInputElement _input(web.Element el) =>
    el.querySelector('input')! as web.HTMLInputElement;

void main() {
  test('leaves a checked radio in the element checked, and shows it checked in the copy', () {
    final el = _box(
      '<input type="radio" name="default" value="a" checked> Card A',
    );
    _box('<input type="radio" name="default" value="b"> Card B');
    final radio = _input(el);
    final preview = bindDragPreview(el, (x: 15, y: 25));
    expect(_input(preview.element).checked, isTrue);
    expect(radio.checked, isTrue);
    preview.remove();
    expect(radio.checked, isTrue);
  });

  test('takes the copy out of named details groups, its own root and any inside, and keeps them open', () {
    final el = web.HTMLDetailsElement()
      ..setAttribute('name', 'faq')
      ..open = true
      ..innerHTML = '<summary>Card A</summary><details name="more" open><summary>More</summary></details>'
          .toJS;
    web.document.body!.append(el);
    addTearDown(() => el.remove());
    final preview = bindDragPreview(el, (x: 15, y: 25));
    final inner = preview.element.querySelectorAll('details');
    final copies = [
      preview.element as web.HTMLDetailsElement,
      for (var i = 0; i < inner.length; i++)
        inner.item(i)! as web.HTMLDetailsElement,
    ];
    expect(
      [for (final copy in copies) (copy.getAttribute('name'), copy.open)],
      [(null, true), (null, true)],
    );
    expect(
      [el.open, (el.querySelector('details')! as web.HTMLDetailsElement).open],
      [true, true],
    );
    preview.remove();
  });

  test('takes a radio inside a label out of its group in the copy only', () {
    final el = _box(
      '<label><input type="radio" name="default" value="a" checked> Card A</label>',
    );
    final preview = bindDragPreview(el, (x: 15, y: 25));
    expect(_input(preview.element).hasAttribute('name'), isFalse);
    expect(_input(el).getAttribute('name'), 'default');
    preview.remove();
  });

  test("keeps other names in the copy, like an icon's", () {
    final el = _box(
      '<ui-icon name="grip"></ui-icon><input name="title" value="Card A">',
    );
    final preview = bindDragPreview(el, (x: 15, y: 25));
    expect(
      preview.element.querySelector('ui-icon')!.getAttribute('name'),
      'grip',
    );
    expect(_input(preview.element).getAttribute('name'), 'title');
    preview.remove();
  });
}
