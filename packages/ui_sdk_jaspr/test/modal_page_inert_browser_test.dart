@TestOn('browser')
library;

import 'package:test/test.dart';
import 'package:ui_sdk_jaspr/src/dialog_layer.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

/// Ports of upstream modal-page-inert.test.ts: an `inert` the page writes
/// while a modal holds an element is the page's to keep. Upstream calls
/// `inertOutside` directly; here each modal is a [DialogLayer], which isolates
/// the page with `inert` while a live region outside it must stay live (the
/// `aria-live` paragraph below).
void main() {
  final layers = <DialogLayer>[];
  final added = <web.Element>[];

  tearDown(() {
    for (final layer in layers.reversed) {
      layer.release();
    }
    layers.clear();
    for (final el in added) {
      el.remove();
    }
    added.clear();
  });

  web.HTMLElement append(web.HTMLElement el) {
    web.document.body!.append(el);
    added.add(el);
    return el;
  }

  ({web.HTMLElement strip, web.HTMLDialogElement dialog}) page() {
    final main = append(web.document.createElement('main') as web.HTMLElement);
    main.append(
      web.document.createElement('p')..setAttribute('aria-live', 'polite'),
    );
    final strip = web.HTMLDivElement();
    main.append(strip);
    final dialog = append(web.HTMLDialogElement()) as web.HTMLDialogElement;
    return (strip: strip, dialog: dialog);
  }

  void Function() open(web.HTMLDialogElement dialog) {
    final layer = DialogLayer();
    layers.add(layer);
    layer.show(dialog, const []);
    return () {
      layers.remove(layer);
      layer.release();
    };
  }

  bool inert(web.Element el) => el.hasAttribute('inert');
  void write(web.Element el, bool value) =>
      value ? el.setAttribute('inert', '') : el.removeAttribute('inert');

  test(
    'an inert the page writes while a modal is open stays after it closes',
    () {
      final (:strip, :dialog) = page();
      final release = open(dialog);
      expect(inert(strip), isTrue);
      write(strip, true);
      release();
      expect(inert(strip), isTrue);
    },
  );

  test("the page's inert stays when another modal releases last", () {
    final (:strip, :dialog) = page();
    final other = append(web.HTMLDialogElement()) as web.HTMLDialogElement;
    final first = open(dialog);
    final second = open(other);
    write(strip, true);
    first();
    second();
    expect(inert(strip), isTrue);
  });

  test('without a write from the page, the modal gives its inert back', () {
    final (:strip, :dialog) = page();
    final release = open(dialog);
    expect(inert(strip), isTrue);
    release();
    expect(inert(strip), isFalse);
  });

  test('an inert the page clears while a modal is open stays cleared', () {
    final (:strip, :dialog) = page();
    final release = open(dialog);
    write(strip, false);
    release();
    expect(inert(strip), isFalse);
  });

  test(
    "an exit animation on a held element isn't taken for the page's write",
    () {
      final (strip: _, :dialog) = page();
      final popup = append(web.HTMLDivElement());
      final release = open(dialog);
      expect(inert(popup), isTrue);
      animateOut(popup, () {});
      release();
      expect(inert(popup), isFalse);
    },
  );

  test("a modal doesn't release an element that was inert when it opened", () {
    final (:strip, :dialog) = page();
    write(strip, true);
    final first = open(dialog);
    write(strip, false);
    final second = open(dialog);
    first();
    expect(inert(strip), isTrue);
    second();
    expect(inert(strip), isFalse);
  });

  test(
    'an element the modal made inert is freed when it moves into the modal',
    () async {
      final (:strip, :dialog) = page();
      final owned = web.HTMLButtonElement();
      strip.append(owned);
      write(owned, true);
      final release = open(dialog);
      expect(inert(strip), isTrue);
      dialog.append(strip);
      await Future<void>.delayed(Duration.zero);
      expect(inert(strip), isFalse);
      expect(inert(owned), isTrue);
      release();
      expect(inert(strip), isFalse);
      expect(inert(owned), isTrue);
    },
  );

  test('an element moved back out of the open modal is inert again', () async {
    final (:strip, :dialog) = page();
    final release = open(dialog);
    final home = strip.parentElement!;
    dialog.append(strip);
    await Future<void>.delayed(Duration.zero);
    expect(inert(strip), isFalse);
    home.append(strip);
    await Future<void>.delayed(Duration.zero);
    expect(inert(strip), isTrue);
    release();
    expect(inert(strip), isFalse);
  });

  // Port of upstream modal-ancestor-title.test.ts.
  test('a dialog a modal opens inside keeps the title that names it', () {
    final (strip: _, :dialog) = page();
    final title = web.document.createElement('h2')
      ..id = 'edit-title'
      ..textContent = 'Edit product';
    final action = web.HTMLButtonElement()..textContent = 'Save';
    dialog
      ..setAttribute('aria-labelledby', 'edit-title')
      ..append(title)
      ..append(action);
    final nested = web.HTMLDialogElement();
    dialog.append(web.HTMLDivElement()..append(nested));
    open(dialog);
    final release = open(nested);
    expect(inert(title), isFalse);
    expect(inert(action), isTrue);
    release();
    expect(inert(action), isFalse);
  });
}
