@TestOn('browser')
library;

import 'dart:js_interop_unsafe';

import 'package:test/test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

// Ported from upstream packages/core/test/scroll-picker.test.ts
// "bindScrollPicker". Upstream fakes the layout; here the list is laid out
// for real with CSS. pickerPosition and nearestEnabled are covered in
// packages/ui_sdk_core/test/upstream/scroll_picker_test.dart.

/// A listbox of three options with the second selected, in [parent] or the
/// body.
web.HTMLElement render([web.Element? parent]) {
  final list = web.document.createElement('div') as web.HTMLElement
    ..setAttribute('role', 'listbox')
    ..setAttribute('aria-label', 'Hour');
  for (var i = 1; i <= 3; i++) {
    list.append(
      web.document.createElement('div')
        ..setAttribute('role', 'option')
        ..setAttribute('aria-selected', i == 2 ? 'true' : 'false')
        ..textContent = '$i',
    );
  }
  (parent ?? web.document.body!).append(list);
  return list;
}

List<web.HTMLElement> optionsOf(web.HTMLElement list) {
  final found = list.querySelectorAll('[role="option"]');
  return [
    for (var i = 0; i < found.length; i++) found.item(i)! as web.HTMLElement,
  ];
}

/// Lays the list out as upstream's fake does: 180px tall with 72px of
/// padding, and 36px options.
void layOut(web.HTMLElement list, {String height = '180px'}) {
  list.style.cssText =
      'box-sizing:border-box;height:$height;padding:72px 0;overflow:auto;'
      'margin:0;border:0';
  for (final option in optionsOf(list)) {
    option.style.cssText = 'height:36px;margin:0;padding:0;border:0';
  }
}

void main() {
  tearDown(() => web.document.body!.textContent = '');

  test(
    'a dropped smooth scroll is completed at the requested option',
    () async {
      final list = render();
      layOut(list);
      final unbind = bindScrollPicker(list);
      addTearDown(unbind);
      final object = list as JSObject;
      final native = object['scrollTo']! as JSFunction;
      object['scrollTo'] = ((web.ScrollToOptions options) {
        if (options.behavior != 'smooth') {
          native.callAsFunction(object, options);
        }
      }).toJS;
      expect(list.scrollTop, 36);
      final options = optionsOf(list);
      options[1].setAttribute('aria-selected', 'false');
      options[2].setAttribute('aria-selected', 'true');
      await Future<void>.delayed(const Duration(milliseconds: 320));
      expect(list.scrollTop, 72);
    },
  );

  test(
    "writes each option's offset from the center, and removes it on cleanup",
    () {
      final list = render();
      final unbind = bindScrollPicker(list);
      final options = optionsOf(list);
      expect(
        options.every(
          (option) =>
              option.style.getPropertyValue('--picker-offset').isNotEmpty,
        ),
        isTrue,
      );
      unbind();
      expect(
        options.any(
          (option) =>
              option.style.getPropertyValue('--picker-offset').isNotEmpty,
        ),
        isFalse,
      );
    },
  );

  test(
    'centers the selected option under a transform that scales the list',
    () {
      final wrapper = web.document.createElement('div') as web.HTMLElement
        ..style.cssText = 'transform:scale(.5);transform-origin:0 0';
      web.document.body!.append(wrapper);
      final list = render(wrapper);
      layOut(list);
      final unbind = bindScrollPicker(list);
      expect(list.scrollTop, 36);
      unbind();
    },
  );

  test("a list with a fractional height isn't taken for a scaled one", () {
    final list = render();
    layOut(list, height: '180.4px');
    final unbind = bindScrollPicker(list);
    expect(list.scrollTop, closeTo(36, .5));
    unbind();
  });

  test('bound while hidden, a scroll as the list shows centers the selected '
      'option and selects nothing', () {
    final list = render();
    list.style.display = 'none';
    final selected = <int>[];
    final unbind = bindScrollPicker(
      list,
      onSelect: (index, _) => selected.add(index),
    );
    layOut(list);
    list.dispatchEvent(web.Event('scroll'));
    expect(list.scrollTop, 36);
    expect(selected, isEmpty);
    unbind();
  });

  test(
    'a value set from outside moves focus from the old option to the new one',
    () async {
      final list = render();
      final options = optionsOf(list);
      for (final option in options) {
        option.setAttribute('tabindex', '-1');
      }
      layOut(list);
      final unbind = bindScrollPicker(list);
      options[1].focus();
      options[1].setAttribute('aria-selected', 'false');
      options[0].setAttribute('aria-selected', 'true');
      await Future<void>.delayed(Duration.zero);
      expect(web.document.activeElement, options[0]);
      unbind();
    },
  );

  test('a Page Down reports the option it moves to', () {
    final list = render();
    final selected = <int>[];
    final unbind = bindScrollPicker(
      list,
      onSelect: (index, _) => selected.add(index),
    );
    list.dispatchEvent(
      web.KeyboardEvent(
        'keydown',
        web.KeyboardEventInit(key: 'PageDown', bubbles: true, cancelable: true),
      ),
    );
    expect(selected, [2]);
    unbind();
  });
}
