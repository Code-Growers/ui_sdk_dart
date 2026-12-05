@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

web.HTMLElement _el(String id) =>
    web.document.getElementById(id) as web.HTMLElement;

Future<void> _measured() async {
  await pumpEventQueue();
  await Future<void>.delayed(const Duration(milliseconds: 50));
}

SdkTabs _tabs(TabsController c, {String? Function(String)? tabHref}) => SdkTabs(
  id: 't',
  label: 'Tabs',
  controller: c,
  tabHref: tabHref,
  tabLabel: (v) => 'Tab ${v.toUpperCase()}',
  panel: (v) => .text('Panel $v'),
);

const _layout =
    '[role=tablist]{position:relative;display:flex;gap:8px} '
    '[role=tablist][aria-orientation=vertical]{flex-direction:column;width:120px} '
    '[role=tab]{width:80px;height:30px}';

@JS('eval')
external JSAny? _eval(String source);

@JS('__sdkIsObserved')
external bool _isObserved(web.Element el);

void main() {
  // tabs.test.ts
  for (final vertical in [false, true]) {
    testClient(
      "follows the screen along the list's axis (vertical=$vertical)",
      (tester) async {
        final c = TabsController(
          ['a', 'b'],
          initial: 'a',
          orientation: vertical
              ? TabsOrientation.vertical
              : TabsOrientation.horizontal,
        );
        tester.pumpComponent(
          div([
            Component.element(tag: 'style', children: [.text(_layout)]),
            _tabs(c),
          ]),
        );
        await _measured();
        final indicator = _el('t-indicator');
        expect(indicator.getAttribute('data-activation-direction'), 'none');
        c.select('b');
        await _measured();
        expect(
          indicator.getAttribute('data-activation-direction'),
          vertical ? 'down' : 'right',
        );
        c.select('a');
        await _measured();
        expect(
          indicator.getAttribute('data-activation-direction'),
          vertical ? 'up' : 'left',
        );
      },
    );
  }

  // tabs-indicator.test.ts
  testClient('the indicator stops watching tabs that left the page', (
    tester,
  ) async {
    _eval('''
      globalThis.__sdkObserved = new Set();
      globalThis.__sdkIsObserved = (el) => __sdkObserved.has(el);
      globalThis.__sdkResizeObserver = globalThis.ResizeObserver;
      globalThis.ResizeObserver = class {
        constructor(callback) { this.mine = new Set(); }
        observe(target) { this.mine.add(target); __sdkObserved.add(target); }
        unobserve(target) { this.mine.delete(target); __sdkObserved.delete(target); }
        disconnect() { for (const t of this.mine) __sdkObserved.delete(t); this.mine.clear(); }
      };
    ''');
    addTearDown(
      () => _eval('globalThis.ResizeObserver = globalThis.__sdkResizeObserver'),
    );
    bool observed(web.Element el) => _isObserved(el);
    final c = TabsController(['a', 'b', 'c'], initial: 'a');
    tester.pumpComponent(_tabs(c));
    await _measured();
    final third = _el('t-tab-c');
    expect(observed(third), isTrue);
    c.replaceTabs(['a', 'b']);
    await _measured();
    expect(third.isConnected, isFalse);
    expect(observed(third), isFalse);
    // Back on the page, it's watched again.
    c.replaceTabs(['a', 'b', 'c']);
    await _measured();
    expect(observed(_el('t-tab-c')), isTrue);
  });

  testClient('the indicator keeps its box while an ancestor hides the list', (
    tester,
  ) async {
    final c = TabsController(['a', 'b'], initial: 'a');
    tester.pumpComponent(
      div(id: 'wrap', [
        Component.element(tag: 'style', children: [.text(_layout)]),
        _tabs(c),
      ]),
    );
    await _measured();
    final indicator = _el('t-indicator');
    String box() => [
      for (final side in ['left', 'top', 'width', 'height'])
        indicator.style.getPropertyValue('--active-tab-$side'),
    ].join(',');
    final shown = box();
    expect(shown, isNot(contains(',,')));
    expect(indicator.style.getPropertyValue('--active-tab-width'), '80px');
    _el('wrap').style.display = 'none';
    await _measured();
    expect(box(), shown);
    expect(indicator.hasAttribute('data-visible'), isTrue);
    _el('wrap').style.display = '';
    c.select('b');
    await _measured();
    expect(box(), isNot(shown));
  });

  // tabs-indicator-direction.test.ts
  testClient('the indicator has its direction before its variables move', (
    tester,
  ) async {
    final c = TabsController(['a', 'b'], initial: 'a');
    tester.pumpComponent(
      div([
        Component.element(tag: 'style', children: [.text(_layout)]),
        _tabs(c),
      ]),
    );
    await _measured();
    final indicator = _el('t-indicator');
    expect(indicator.getAttribute('data-activation-direction'), 'none');
    final seen = <(String, String?)>[];
    final observer = web.MutationObserver(
      ((JSArray<web.MutationRecord> records, web.MutationObserver _) {
        for (final record in records.toDart) {
          seen.add((record.attributeName!, record.oldValue));
        }
      }).toJS,
    );
    observer.observe(
      indicator,
      web.MutationObserverInit(attributes: true, attributeOldValue: true),
    );
    _el('t-tab-b').click();
    await _measured();
    observer.disconnect();
    // Each record holds the value before it, so the value after it is the
    // next record's for that attribute, or the final one.
    String? after(int index) {
      final name = seen[index].$1;
      for (var k = index + 1; k < seen.length; k++) {
        if (seen[k].$1 == name) return seen[k].$2;
      }
      return indicator.getAttribute(name);
    }

    String? directionAt(int index) {
      String? value = 'none';
      for (var k = 0; k < index; k++) {
        if (seen[k].$1 == 'data-activation-direction') value = after(k);
      }
      return value;
    }

    // The writes that set a variable, not ones that cleared the style.
    final writes = [
      for (final (i, (name, _)) in seen.indexed)
        if (name == 'style' && (after(i) ?? '').contains('--active-tab')) i,
    ];
    expect(writes, isNotEmpty, reason: '$seen');
    expect(
      {for (final i in writes) directionAt(i)},
      {'right'},
      reason: '$seen',
    );
    expect(indicator.getAttribute('data-activation-direction'), 'right');
  });

  // tabs-links.test.ts
  testClient(
    'a tab rendered as a link drops the button type once it binds, and a button keeps it',
    (tester) async {
      final c = TabsController(['a', 'b'], initial: 'b');
      tester.pumpComponent(_tabs(c, tabHref: (v) => v == 'a' ? '#a' : null));
      await pumpEventQueue();
      final link = _el('t-tab-a'), button = _el('t-tab-b');
      expect(link.tagName, 'A');
      expect(link.getAttribute('href'), '#a');
      expect(link.getAttribute('role'), 'tab');
      expect(link.hasAttribute('type'), isFalse);
      expect(button.tagName, 'BUTTON');
      expect(button.getAttribute('role'), 'tab');
      expect(button.getAttribute('type'), 'button');
      // A press with a modifier opens the link elsewhere.
      final stay = ((web.Event event) => event.preventDefault()).toJS;
      web.document.addEventListener('click', stay);
      addTearDown(() => web.document.removeEventListener('click', stay));
      link.dispatchEvent(
        web.MouseEvent(
          'click',
          web.MouseEventInit(bubbles: true, cancelable: true, ctrlKey: true),
        ),
      );
      await pumpEventQueue();
      expect(c.selected, 'b');
      link.click();
      await pumpEventQueue();
      expect(c.selected, 'a');
    },
  );
}
