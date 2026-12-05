@TestOn('browser')
library;

import 'dart:js_interop';

import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

@JS('Object.defineProperty')
external JSObject _define(JSObject obj, JSString key, JSObject descriptor);
@JS('Reflect.deleteProperty')
external bool _remove(JSObject obj, JSString key);

void _platform(String name) {
  final nav = web.window.navigator;
  _define(
    nav,
    'platform'.toJS,
    {'configurable': true, 'value': name}.jsify()! as JSObject,
  );
  addTearDown(() => _remove(nav, 'platform'.toJS));
}

web.HTMLElement _el(String id) =>
    web.document.getElementById(id) as web.HTMLElement;

web.KeyboardEvent _key(String key, {bool ctrl = false, bool meta = false}) {
  final event = web.KeyboardEvent(
    'keydown',
    web.KeyboardEventInit(
      key: key,
      ctrlKey: ctrl,
      metaKey: meta,
      bubbles: true,
      cancelable: true,
    ),
  );
  _el('letter-trigger').dispatchEvent(event);
  return event;
}

// Ported from select-list-name.test.ts: a list that points at its trigger is
// named after the value the trigger shows, so an open list copies the
// trigger's name instead.
void main() {
  Future<SelectController> open(
    ClientTester tester, {
    String label = '',
    String? triggerLabel,
    String? searchLabel,
    void Function()? mounted,
  }) async {
    final c = SelectController(const [
      SelectOption('a', 'Alpha'),
      SelectOption('b', 'Beta'),
    ], initial: 'b');
    tester.pumpComponent(
      SdkSelect(
        id: 'letter',
        label: label,
        triggerLabel: triggerLabel,
        searchLabel: searchLabel,
        placeholder: 'Pick',
        controller: c,
        keepMounted: true,
      ),
    );
    await pumpEventQueue();
    mounted?.call();
    _el('letter-trigger').click();
    await pumpEventQueue();
    expect(c.isOpen, isTrue);
    return c;
  }

  List<String?> naming(web.Element el) => [
    el.getAttribute('aria-label'),
    el.getAttribute('aria-labelledby'),
  ];
  List<String?> list() => naming(_el('letter-list'));

  testClient(
    "a closed list points at its trigger, so the name is the trigger's alone",
    (tester) async {
      final c = await open(tester, triggerLabel: 'Letter');
      _el('letter-trigger').click();
      await pumpEventQueue();
      expect(c.isOpen, isFalse);
      expect(list(), [null, 'letter-trigger']);
    },
  );

  testClient('a trigger named by aria-label names the list', (tester) async {
    await open(tester, triggerLabel: 'Letter');
    expect(list(), ['Letter', null]);
  });

  testClient('a trigger named by a label element names the list', (
    tester,
  ) async {
    // The test page replaces the body when it mounts, so the label goes in after.
    await open(
      tester,
      mounted: () {
        final label = web.document.body!.appendChild(
          web.document.createElement('label'),
        ) as web.HTMLLabelElement;
        addTearDown(() => label.remove());
        label.htmlFor = 'letter-trigger';
        label.textContent = 'Letter';
      },
    );
    expect(list(), ['Letter', null]);
  });

  testClient("a list around a search field takes the trigger's name too", (
    tester,
  ) async {
    await open(tester, triggerLabel: 'Letter', searchLabel: 'Search');
    expect(list(), ['Letter', null]);
    final content = _el('letter-list').closest('[data-slot=choice-popup]')!;
    expect(naming(content), [null, null]);
  });

  testClient("a select's own label names the list by reference", (
    tester,
  ) async {
    await open(tester, label: 'Letter');
    expect(list(), [null, 'letter-label']);
  });

  testClient('a trigger with no name keeps the list pointing at it', (
    tester,
  ) async {
    await open(tester);
    expect(list(), [null, 'letter-trigger']);
  });

  // Ported from select-virtual-focus.test.ts.
  testClient(
    'keys on the trigger mark the list as used by keyboard after a pointer opened it',
    (tester) async {
      final c = SelectController(const [
        SelectOption('a', 'Alpha'),
        SelectOption('c', 'Gamma'),
      ]);
      tester.pumpComponent(
        SdkSelect(
          id: 'letter',
          label: '',
          triggerLabel: 'Letter',
          placeholder: 'Pick',
          controller: c,
        ),
      );
      await pumpEventQueue();
      final trigger = _el('letter-trigger')..focus();
      trigger.dispatchEvent(
        web.PointerEvent(
          'pointerdown',
          web.PointerEventInit(
            bubbles: true,
            cancelable: true,
            pointerType: 'mouse',
            button: 0,
            isPrimary: true,
          ),
        ),
      );
      await pumpEventQueue();
      expect(c.isOpen, isTrue);
      web.Element content() =>
          _el('letter-list').closest('[data-slot=choice-popup]')!;
      expect(content().getAttribute('data-modality'), 'pointer');
      _key('ArrowDown');
      await pumpEventQueue();
      expect(content().getAttribute('data-modality'), 'keyboard');
    },
  );

  // Ported from listbox-keyboard.test.ts "select list keys".
  Future<SelectController> fruits(ClientTester tester) async {
    final c = SelectController(const [
      SelectOption('apple', 'Apple'),
      SelectOption('banana', 'Banana'),
      SelectOption('cherry', 'Cherry'),
      SelectOption('date', 'Date'),
    ]);
    tester.pumpComponent(
      SdkSelect(
        id: 'letter',
        label: 'Fruit',
        placeholder: 'Pick',
        controller: c,
      ),
    );
    await pumpEventQueue();
    _el('letter-trigger').focus();
    c.open();
    await pumpEventQueue();
    // Opening highlights the first item here, where upstream highlights none.
    expect(c.active, 'apple');
    return c;
  }

  testClient(
    'select: Ctrl+N and Ctrl+P move the highlight on Apple platforms',
    (tester) async {
      _platform('MacIntel');
      final c = await fruits(tester);
      _key('n', ctrl: true);
      await pumpEventQueue();
      expect(c.active, 'banana');
      expect(
        _el('letter-trigger').getAttribute('aria-activedescendant'),
        isNotNull,
      );
      _key('p', ctrl: true);
      await pumpEventQueue();
      expect(c.active, 'apple');
    },
  );

  testClient('select: Ctrl+N moves nothing on other platforms', (tester) async {
    _platform('Linux x86_64');
    final c = await fruits(tester);
    final event = _key('n', ctrl: true);
    await pumpEventQueue();
    expect(c.active, 'apple');
    expect(event.defaultPrevented, isFalse);
  });

  testClient('select: Cmd with an arrow highlights the last or first item', (
    tester,
  ) async {
    final c = await fruits(tester);
    _key('ArrowDown', meta: true);
    await pumpEventQueue();
    expect(c.active, 'date');
    _key('ArrowUp', meta: true);
    await pumpEventQueue();
    expect(c.active, 'apple');
  });
}
