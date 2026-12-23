@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

web.HTMLElement _el(String id) =>
    web.document.getElementById(id) as web.HTMLElement;

void _key(web.HTMLElement el, String key) => el.dispatchEvent(
  web.KeyboardEvent(
    'keydown',
    web.KeyboardEventInit(key: key, bubbles: true, cancelable: true),
  ),
);

const _options = [
  SelectOption('a', 'Apple'),
  SelectOption('b', 'Banana'),
  SelectOption('c', 'Cherry'),
];

void main() {
  testClient('listbox arrows skip options the page hides', (tester) async {
    final c = ListboxController(_options);
    tester.pumpComponent(
      SdkListbox(
        id: 'fruit',
        label: 'Fruit',
        controller: c,
        virtualFocus: true,
      ),
    );
    await pumpEventQueue();
    _el('fruit-b').style.display = 'none';
    final list = _el('fruit')..focus();
    _key(list, 'Home');
    expect(c.active, 'a');
    _key(list, 'ArrowDown');
    expect(c.active, 'c');
    // A list that isn't showing hides none of its options.
    list.style.display = 'none';
    expect(c.hidesOption!('b'), isFalse);
  });

  testClient('select arrows skip options the page hides', (tester) async {
    final c = SelectController(_options);
    tester.pumpComponent(
      SdkSelect(id: 'pick', label: 'Pick', placeholder: 'Pick', controller: c),
    );
    await pumpEventQueue();
    _el('pick-trigger').click();
    await pumpEventQueue();
    expect(c.active, 'a');
    _el('pick-option-b').style.visibility = 'hidden';
    c.step(1);
    expect(c.active, 'c');
  });

  testClient('toolbar arrows skip buttons the page hides', (tester) async {
    tester.pumpComponent(
      SdkToolbar(
        id: 'bar',
        label: 'Bar',
        controller: ToolbarController(const [
          ToolbarItem.button('one', 'One'),
          ToolbarItem.button('two', 'Two'),
          ToolbarItem.button('three', 'Three'),
        ]),
      ),
    );
    await pumpEventQueue();
    _el('bar-two').style.display = 'none';
    final one = _el('bar-one')..focus();
    _key(one, 'ArrowRight');
    expect(web.document.activeElement, _el('bar-three'));
  });

  testClient("a select's search field shows the text its owner kept", (
    tester,
  ) async {
    final c = SelectController(_options, onQueryChange: (e) => e.cancel());
    tester.pumpComponent(
      div([
        SdkSelect(
          id: 'pick',
          label: 'Pick',
          placeholder: 'Pick',
          searchLabel: 'Search',
          controller: c,
        ),
      ]),
    );
    await pumpEventQueue();
    _el('pick-trigger').click();
    await pumpEventQueue();
    final input = _el('pick-search') as web.HTMLInputElement;
    input.value = 'ban';
    input.dispatchEvent(web.InputEvent('input'));
    expect(c.query, '');
    expect(input.value, '');
  });
}
