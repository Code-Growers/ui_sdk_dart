@TestOn('browser')
library;

import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/src/list_option_reveal.dart';
import 'package:universal_web/web.dart' as web;

// Ported from list-reveal.test.ts: how far a list scrolls to show an item,
// only as far as it takes, keeping the item clear of the list's scroll
// padding. Upstream fakes layout in jsdom; here the browser lays out a 100px
// list with a 1px border and twenty 20px options. Dart has no separate
// `scrollToShow`, so its cases run through `revealListOption` with the same
// numbers.
({web.HTMLElement root, List<web.HTMLElement> options}) _list(
  String padding, {
  String? scale,
}) {
  final host = web.document.createElement('div') as web.HTMLElement;
  if (scale != null) {
    host.setAttribute('style', 'transform:scale($scale);transform-origin:0 0');
  }
  final root = web.document.createElement('div') as web.HTMLElement;
  root.setAttribute(
    'style',
    'height:100px;width:100px;border:1px solid;overflow-y:auto;$padding',
  );
  final options = [
    for (var i = 0; i < 20; i++)
      root.appendChild(web.document.createElement('div')) as web.HTMLElement
        ..setAttribute('style', 'height:20px'),
  ];
  host.appendChild(root);
  web.document.body!.appendChild(host);
  addTearDown(() => host.remove());
  return (root: root, options: options);
}

const _padded = 'scroll-padding-top:32px;scroll-padding-bottom:32px';

void main() {
  test('scrollToShow: keeps the span its padding away from the edge it scrolls toward', () {
    final (:root, :options) = _list(_padded);
    revealListOption(options[5], root);
    expect(root.scrollTop, 52);
    root.scrollTop = 200;
    revealListOption(options[8], root);
    expect(root.scrollTop, 128);
  });

  test('scrollToShow: is unchanged without padding', () {
    final (:root, :options) = _list('');
    revealListOption(options[5], root);
    expect(root.scrollTop, 20);
    root.scrollTop = 200;
    revealListOption(options[8], root);
    expect(root.scrollTop, 160);
  });

  test(
    'revealInList: keeps an option clear of the scroll padding at both ends',
    () {
      final (:root, :options) = _list(_padded);
      revealListOption(options[5], root);
      expect(root.scrollTop, 52);
      root.scrollTop = 200;
      revealListOption(options[8], root);
      expect(root.scrollTop, 128);
      revealListOption(options[19], root);
      expect(root.scrollTop, 300);
    },
  );

  test('revealInList: reads padding of auto as none', () {
    final (:root, :options) = _list(
      'scroll-padding-top:auto;scroll-padding-bottom:auto',
    );
    expect(web.window.getComputedStyle(root).scrollPaddingTop, 'auto');
    revealListOption(options[5], root);
    expect(root.scrollTop, 20);
    root.scrollTop = 200;
    revealListOption(options[8], root);
    expect(root.scrollTop, 160);
  });

  test(
    'reveals an option inside a scaled ancestor, like a popup that scales in',
    () {
      final (:root, :options) = _list('', scale: '0.95');
      // At scale 0.95 every box shrinks, and the scroll position doesn't.
      expect(root.getBoundingClientRect().height, closeTo(102 * 0.95, 0.01));
      revealListOption(options[15], root);
      expect(root.scrollTop, closeTo(220, 1));
    },
  );
}
