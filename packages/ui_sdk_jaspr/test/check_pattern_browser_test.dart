@TestOn('browser')
library;

// Ported from upstream packages/core/test/check-pattern.test.ts: checkPattern
// on our Jaspr components, and on hand-made markup broken the ways APG
// patterns break.

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/testing.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

web.HTMLElement byId(String id) =>
    web.document.getElementById(id)! as web.HTMLElement;

List<web.HTMLElement> all(web.Element scope, String selector) {
  final nodes = scope.querySelectorAll(selector);
  return [
    for (var i = 0; i < nodes.length; i++) nodes.item(i)! as web.HTMLElement,
  ];
}

/// Completes with the message checkPattern threw, or null when it passed.
Future<String?> problemsOf(web.Element root, String pattern) async {
  try {
    await checkPattern(root, pattern);
    return null;
  } on CheckPatternError catch (error) {
    return error.message;
  }
}

Future<void> mount(ClientTester tester, Component component) async {
  tester.pumpComponent(component);
  await pumpEventQueue();
  await settle();
}

// Hand-made markup, in the page as is.
web.HTMLElement render(String markup) {
  final container = web.document.createElement('div') as web.HTMLElement;
  container.innerHTML = markup.trim().toJS;
  web.document.body!.append(container);
  return container.firstElementChild! as web.HTMLElement;
}

// Roving focus done by hand: arrows, Home and End move focus and the tab stop
// among `selector`'s items, wrapping, and `onMove` runs on the item they reach.
web.HTMLElement rove(
  web.HTMLElement container,
  String selector, {
  String next = 'ArrowDown',
  String previous = 'ArrowUp',
  void Function(web.HTMLElement item)? onMove,
}) {
  container.addEventListener(
    'keydown',
    ((web.KeyboardEvent event) {
      final items = all(container, selector);
      final index = items.indexWhere(
        (item) => item == web.document.activeElement,
      );
      final moves = {
        next: index + 1,
        previous: index - 1,
        'Home': 0,
        'End': items.length - 1,
      };
      final move = moves[event.key];
      if (move == null) return;
      event.preventDefault();
      final target = items[(move + items.length) % items.length];
      for (final item in items) {
        item.tabIndex = item == target ? 0 : -1;
      }
      target.focus();
      onMove?.call(target);
    }).toJS,
  );
  return container;
}

// Selection that follows focus, by aria-selected.
void Function(web.HTMLElement) selectOnly(String selector) => (item) {
  for (final other in all(item.closest('[role]')!.parentElement!, selector)) {
    other.setAttribute('aria-selected', '${other == item}');
  }
};

void onKey(web.Element el, void Function(web.KeyboardEvent event) handler) =>
    el.addEventListener('keydown', handler.toJS);

void onClick(web.Element el, void Function(web.Event event) handler) =>
    el.addEventListener('click', handler.toJS);

// A combobox whose popup is a grid, like a date picker's: ArrowDown opens it
// and Escape closes it, with focus on the input throughout.
web.HTMLElement gridCombobox(String haspopup) {
  final root = render('''
    <div>
      <input role="combobox" aria-label="Date" aria-expanded="false" aria-controls="dates" $haspopup>
      <div role="grid" id="dates" aria-label="Dates" hidden><div role="row"><div role="gridcell">1</div></div></div>
    </div>''');
  final input = root.querySelector('input')!;
  final grid = root.querySelector('[role=grid]')! as web.HTMLElement;
  onKey(input, (event) {
    if (event.key != 'ArrowDown' && event.key != 'Escape') return;
    if (event.key == 'Escape') {
      grid.setAttribute('hidden', '');
    } else {
      grid.removeAttribute('hidden');
    }
    input.setAttribute('aria-expanded', '${event.key == 'ArrowDown'}');
  });
  return root;
}

// Tab wraps by hand inside `#box`, the way a dialog keeps focus inside, from its first button.
web.HTMLElement trapTab(web.HTMLElement root) {
  final box = root.querySelector('#box')!;
  onKey(box, (event) {
    if (event.key != 'Tab') return;
    event.preventDefault();
    final stops = all(box, 'button');
    final index = stops.indexWhere(
      (stop) => stop == web.document.activeElement,
    );
    stops[(index + (event.shiftKey ? stops.length - 1 : 1)) % stops.length]
        .focus();
  });
  (root.querySelector('#one')! as web.HTMLElement).focus();
  return root;
}

void main() {
  group('our primitives pass', () {
    Component tabsOf(TabsController controller) => SdkTabs(
      id: 'settings',
      label: 'Settings',
      controller: controller,
      tabLabel: (value) =>
          const {'a': 'Account', 'b': 'Password', 'c': 'Billing'}[value]!,
      panel: (value) => .text('Panel $value'),
    );

    testClient('tabs', (tester) async {
      final tabs = TabsController(['a', 'b', 'c'], initial: 'a');
      await mount(tester, tabsOf(tabs));
      expect(await problemsOf(byId('settings'), 'tabs'), isNull);
      expect(tabs.selected, 'a');
      expect(web.document.activeElement?.id, 'settings-tab-a');
    });

    testClient('tabs right to left', (tester) async {
      final tabs = TabsController(['a', 'b', 'c'], initial: 'b');
      await mount(tester, div(attributes: {'dir': 'rtl'}, [tabsOf(tabs)]));
      expect(await problemsOf(byId('settings'), 'tabs'), isNull);
      expect(tabs.selected, 'b');
    });

    testClient('vertical tabs with manual activation', (tester) async {
      final tabs = TabsController(
        ['a', 'b', 'c'],
        initial: 'a',
        orientation: TabsOrientation.vertical,
        activation: TabsActivation.manual,
      );
      await mount(tester, tabsOf(tabs));
      expect(await problemsOf(byId('settings'), 'tabs'), isNull);
      expect(tabs.selected, 'a');
    });

    testClient('listbox', (tester) async {
      final list = ListboxController(
        const [
          SelectOption('apple', 'Apple'),
          SelectOption('banana', 'Banana'),
          SelectOption('cherry', 'Cherry'),
          SelectOption('date', 'Date'),
        ],
        initial: const ['banana'],
      );
      await mount(
        tester,
        SdkListbox(id: 'fruit', label: 'Fruit', controller: list),
      );
      expect(await problemsOf(byId('fruit'), 'listbox'), isNull);
      expect(list.value, ['banana']);
    });

    testClient('multi-select listbox', (tester) async {
      final list = ListboxController(
        const [
          SelectOption('apple', 'Apple'),
          SelectOption('banana', 'Banana'),
          SelectOption('cherry', 'Cherry'),
        ],
        initial: const ['cherry'],
        multiple: true,
      );
      await mount(
        tester,
        SdkListbox(id: 'toppings', label: 'Toppings', controller: list),
      );
      expect(await problemsOf(byId('toppings'), 'listbox'), isNull);
      expect(list.value, ['cherry']);
    });

    testClient('the open list of a select, which its trigger owns', (
      tester,
    ) async {
      final select = SelectController(
        const [
          SelectOption('apple', 'Apple'),
          SelectOption('banana', 'Banana'),
          SelectOption('cherry', 'Cherry'),
        ],
        initial: 'banana',
        initialOpen: true,
      );
      await mount(
        tester,
        SdkSelect(
          id: 'fruit',
          label: 'Fruit',
          placeholder: 'Choose',
          controller: select,
        ),
      );
      // Focus stays on the trigger, which names the active option.
      byId('fruit-trigger').focus();
      await settle();
      expect(await problemsOf(byId('fruit-list'), 'listbox'), isNull);
      expect(select.selected, 'banana');
      expect(select.isOpen, isTrue);
    });

    SdkMenuController menuOf(List<String> labels) => SdkMenuController([
      for (final label in labels) MenuEntry(label.toLowerCase(), label),
    ]);

    testClient('menu', (tester) async {
      await mount(
        tester,
        div(id: 'root', [
          SdkMenu(
            id: 'edit',
            label: 'Edit',
            controller: menuOf(['Cut', 'Copy', 'Paste']),
          ),
        ]),
      );
      await clickElement(byId('edit-trigger'));
      expect(await problemsOf(byId('root'), 'menu'), isNull);
    });

    testClient('menu opened from the keyboard', (tester) async {
      await mount(
        tester,
        div(id: 'root', [
          SdkMenu(
            id: 'file',
            label: 'File',
            controller: menuOf(['New', 'Open', 'Save']),
          ),
        ]),
      );
      byId('file-trigger').focus();
      await pressKeys(web.document, ['Enter']);
      expect(await problemsOf(byId('root'), 'menu'), isNull);
    });

    Component radiosOf(RadioController<String> controller, {String? name}) =>
        SdkRadioGroup<String>(
          id: 'size',
          label: 'Size',
          name: name,
          controller: controller,
          itemBuilder: (value, _) =>
              .text(const {'s': 'Small', 'm': 'Medium', 'l': 'Large'}[value]!),
        );

    testClient('radio group', (tester) async {
      final radios = RadioController(['s', 'm', 'l'], initial: 'm');
      await mount(tester, radiosOf(radios));
      expect(await problemsOf(byId('size'), 'radio-group'), isNull);
      expect(radios.value, 'm');
    });

    // Our radios are native inputs, so the ones a form submits are the radios themselves.
    testClient('radio group with the hidden native radios a form needs', (
      tester,
    ) async {
      final radios = RadioController(['s', 'm'], initial: 'm');
      await mount(tester, radiosOf(radios, name: 'size'));
      expect(await problemsOf(byId('size'), 'radio-group'), isNull);
    });

    testClient('toolbar', (tester) async {
      await mount(
        tester,
        SdkToolbar(
          id: 'format',
          label: 'Format',
          controller: ToolbarController(const [
            ToolbarItem.button('bold', 'Bold'),
            ToolbarItem.button('italic', 'Italic'),
            ToolbarItem.button('underline', 'Underline'),
          ]),
        ),
      );
      expect(await problemsOf(byId('format'), 'toolbar'), isNull);
    });

    testClient('tree', (tester) async {
      await mount(
        tester,
        SdkTree(
          id: 'files',
          label: 'Files',
          controller: TreeController([
            TreeItem(
              'src',
              'src',
              children: [
                TreeItem('index', 'index.ts'),
                TreeItem('util', 'util.ts'),
              ],
            ),
            TreeItem('docs', 'docs'),
            TreeItem('readme', 'README.md'),
          ]),
        ),
      );
      expect(await problemsOf(byId('files'), 'tree'), isNull);
    });

    testClient('accordion', (tester) async {
      await mount(
        tester,
        SdkAccordion(
          id: 'faq',
          controller: AccordionController(['a', 'b']),
          triggerBuilder: (value, _) =>
              .text(value == 'a' ? 'Shipping' : 'Returns'),
          panelBuilder: (value) =>
              .text(value == 'a' ? 'Ships in a day.' : 'Within a month.'),
        ),
      );
      expect(await problemsOf(byId('faq'), 'accordion'), isNull);
    });

    testClient('disclosure', (tester) async {
      await mount(
        tester,
        div(id: 'root', [
          SdkCollapsible(
            id: 'details',
            trigger: .text('Details'),
            content: .text('More about it.'),
          ),
        ]),
      );
      expect(await problemsOf(byId('root'), 'disclosure'), isNull);
    });

    web.Element control(String role) =>
        web.document.querySelector('[role=$role]')!;

    testClient('switch', (tester) async {
      await mount(tester, SdkSwitch(child: .text('Wi-Fi')));
      expect(await problemsOf(control('switch'), 'switch'), isNull);
      expect(control('switch').getAttribute('aria-checked'), 'false');
    });

    testClient('checkbox', (tester) async {
      await mount(tester, SdkCheckbox(child: .text('Accept')));
      expect(await problemsOf(control('checkbox'), 'checkbox'), isNull);
      expect(control('checkbox').getAttribute('aria-checked'), 'false');
    });

    testClient(
      'an indeterminate checkbox, which Space never makes indeterminate again',
      (tester) async {
        await mount(
          tester,
          SdkCheckbox(defaultValue: CheckState.mixed, child: .text('All')),
        );
        expect(await problemsOf(control('checkbox'), 'checkbox'), isNull);
      },
    );

    testClient('slider', (tester) async {
      await mount(
        tester,
        SdkSlider(
          id: 'volume',
          controller: SliderController(initial: [30]),
          thumbLabel: (_) => 'Volume',
        ),
      );
      expect(await problemsOf(byId('volume'), 'slider'), isNull);
    });

    testClient('read-only controls, which take focus and keep their state', (
      tester,
    ) async {
      final radios = RadioController(
        ['s', 'm', 'l'],
        initial: 'm',
        readOnly: true,
      );
      await mount(
        tester,
        div([
          SdkSwitch(
            defaultChecked: true,
            readOnly: true,
            child: .text('Wi-Fi'),
          ),
          SdkCheckbox(readOnly: true, child: .text('Accept')),
          SdkSlider(
            id: 'volume',
            controller: SliderController(initial: [30]),
            thumbLabel: (_) => 'Volume',
            readOnly: true,
          ),
          radiosOf(radios),
        ]),
      );
      expect(await problemsOf(control('switch'), 'switch'), isNull);
      expect(await problemsOf(control('checkbox'), 'checkbox'), isNull);
      expect(await problemsOf(byId('volume'), 'slider'), isNull);
      expect(await problemsOf(byId('size'), 'radio-group'), isNull);
      expect(radios.value, 'm');
    });

    Component sharePopover({bool trapFocus = false}) => div(id: 'root', [
      SdkPopover<void, void>(
        id: 'share',
        label: 'Share',
        title: 'Share',
        trigger: 'Share',
        showClose: true,
        trapFocus: trapFocus,
        controller: PopoverController<void, void>(),
        content: (_) => button([.text('Copy link')]),
      ),
      button([.text('After')]),
    ]);

    testClient('a non-modal popover passes as a dialog without aria-modal', (
      tester,
    ) async {
      await mount(tester, sharePopover());
      await clickElement(byId('share-trigger'));
      expect(await problemsOf(byId('root'), 'dialog'), isNull);
    });

    for (final kind in ['popover', 'dialog']) {
      testClient(
        'a $kind that only traps focus passes as a dialog without aria-modal',
        (tester) async {
          await mount(
            tester,
            kind == 'popover'
                ? sharePopover(trapFocus: true)
                : div(id: 'root', [
                    SdkDialog<void, void>(
                      id: 'share',
                      title: 'Share',
                      trigger: 'Share',
                      trapFocus: true,
                      controller: DialogController<void, void>(),
                      content: (_) => button([.text('Copy link')]),
                    ),
                    button([.text('After')]),
                  ]),
          );
          await clickElement(byId('share-trigger'));
          expect(await problemsOf(byId('root'), 'dialog'), isNull);
          expect(byId('share').hasAttribute('aria-modal'), isFalse);
        },
      );
    }

    testClient('dialog', (tester) async {
      await mount(
        tester,
        div(id: 'root', [
          SdkDialog<void, void>(
            id: 'settings',
            title: 'Settings',
            trigger: 'Open',
            controller: DialogController<void, void>(),
            content: (_) => button([.text('Save')]),
          ),
        ]),
      );
      await clickElement(byId('settings-trigger'));
      expect(await problemsOf(byId('root'), 'dialog'), isNull);
    });

    testClient('alert dialog', (tester) async {
      await mount(
        tester,
        div(id: 'root', [
          SdkDialog<void, void>(
            id: 'delete',
            title: 'Delete the file?',
            description: "It can't be undone.",
            closeLabel: 'Cancel',
            trigger: 'Delete',
            controller: DialogController<void, void>(alert: true),
            content: (_) => Component.fragment(const []),
          ),
        ]),
      );
      await clickElement(byId('delete-trigger'));
      expect(await problemsOf(byId('root'), 'alertdialog'), isNull);
    });

    Component comboboxOf() => div(id: 'root', [
      SdkCombobox(
        id: 'fruit',
        label: 'Fruit',
        controller: ComboboxController(const [
          SelectOption('Apple', 'Apple'),
          SelectOption('Banana', 'Banana'),
          SelectOption('Cherry', 'Cherry'),
        ]),
      ),
    ]);

    testClient('combobox, always open', (tester) async {
      final c = CommandController(const [
        CommandItem('new', 'New file'),
        CommandItem('open', 'Open file'),
      ]);
      await mount(
        tester,
        div(id: 'root', [
          SdkCommand(id: 'cmd', label: 'Search', controller: c),
        ]),
      );
      expect(await problemsOf(byId('root'), 'combobox'), isNull);
    });

    testClient('combobox, open', (tester) async {
      await mount(tester, comboboxOf());
      (web.document.querySelector('[role=combobox]')! as web.HTMLElement)
          .focus();
      await pressKeys(web.document, ['ArrowDown']);
      expect(await problemsOf(byId('root'), 'combobox'), isNull);
    });

    testClient('combobox, closed', (tester) async {
      await mount(tester, comboboxOf());
      expect(await problemsOf(byId('root'), 'combobox'), isNull);
    });
  });

  group('hand-made markup', () {
    tearDown(() => web.document.body!.textContent = '');

    // Our menubar composes a menu per item; this checks the menubar keys alone.
    test('a hand-made menubar passes', () async {
      final root = render('''
        <div role="menubar" aria-label="App">
          <div role="menuitem" tabindex="0">File</div>
          <div role="menuitem" tabindex="-1">Edit</div>
          <div role="menuitem" tabindex="-1">View</div>
        </div>''');
      rove(root, '[role=menuitem]', next: 'ArrowRight', previous: 'ArrowLeft');
      expect(await problemsOf(root, 'menubar'), isNull);
    });

    test(
      'a hand-made vertical menubar passes, its menus opening with ArrowRight',
      () async {
        final root = render('''
        <div>
          <div role="menubar" aria-label="App" aria-orientation="vertical">
            <div role="menuitem" tabindex="0" aria-haspopup="menu" aria-expanded="false" aria-controls="file-menu">File</div>
            <div role="menuitem" tabindex="-1">Edit</div>
            <div role="menuitem" tabindex="-1">View</div>
          </div>
          <div role="menu" id="file-menu" aria-label="File" hidden>
            <div role="menuitem" tabindex="-1">New</div>
            <div role="menuitem" tabindex="-1">Open</div>
          </div>
        </div>''');
        final bar = root.querySelector('[role=menubar]')! as web.HTMLElement;
        final file = bar.querySelector('[aria-haspopup]')! as web.HTMLElement;
        final fileMenu = root.querySelector('#file-menu')! as web.HTMLElement;
        rove(bar, '[role=menuitem]');
        void openMenu(bool open) {
          if (open) {
            fileMenu.removeAttribute('hidden');
          } else {
            fileMenu.setAttribute('hidden', '');
          }
          file.setAttribute('aria-expanded', '$open');
          (open
                  ? fileMenu.querySelector('[role=menuitem]')!
                        as web.HTMLElement
                  : file)
              .focus();
        }

        onKey(file, (event) {
          if (event.key == 'ArrowRight') openMenu(true);
        });
        onKey(fileMenu, (event) {
          if (event.key == 'Escape') openMenu(false);
        });
        expect(await problemsOf(root, 'menubar'), isNull);
      },
    );

    web.HTMLElement handSlider(
      String markup,
      Map<String, double Function(double)> moves,
      double max,
      String Function(double) write,
    ) {
      final root = render(markup);
      onKey(root, (event) {
        final move = moves[event.key];
        if (move == null) return;
        event.preventDefault();
        final value = move(double.parse(root.getAttribute('aria-valuenow')!))
            .clamp(0.0, max);
        root.setAttribute('aria-valuenow', write(value));
      });
      return root;
    }

    test('a hand-made slider with a range past a hundred steps gets its value back', () async {
      final root = handSlider(
        '<div role="slider" tabindex="0" aria-label="Volume" aria-valuemin="0" aria-valuemax="1000" aria-valuenow="500"></div>',
        {
          'ArrowRight': (value) => value + 1,
          'ArrowUp': (value) => value + 1,
          'ArrowLeft': (value) => value - 1,
          'ArrowDown': (value) => value - 1,
          'PageUp': (value) => value + 100,
          'PageDown': (value) => value - 100,
          'Home': (_) => 0,
          'End': (_) => 1000,
        },
        1000,
        (value) => '${value.round()}',
      );
      expect(await problemsOf(root, 'slider'), isNull);
      expect(root.getAttribute('aria-valuenow'), '500');
    });

    test(
      'a hand-made slider with fractional steps gets its value back',
      () async {
        final root = handSlider(
          '<div role="slider" tabindex="0" aria-label="Opacity" aria-valuemin="0" aria-valuemax="1" aria-valuenow="0.5"></div>',
          {
            'ArrowRight': (value) => value + 0.1,
            'ArrowUp': (value) => value + 0.1,
            'ArrowLeft': (value) => value - 0.1,
            'ArrowDown': (value) => value - 0.1,
            'PageUp': (value) => value + 0.3,
            'PageDown': (value) => value - 0.3,
            'Home': (_) => 0,
            'End': (_) => 1,
          },
          1,
          (value) {
            final fixed = double.parse(value.toStringAsFixed(6));
            return fixed == fixed.truncateToDouble()
                ? '${fixed.toInt()}'
                : '$fixed';
          },
        );
        expect(await problemsOf(root, 'slider'), isNull);
        expect(root.getAttribute('aria-valuenow'), '0.5');
      },
    );

    test('a hand-made combobox with a grid popup passes with aria-haspopup naming it', () async {
      expect(
        await problemsOf(gridCombobox('aria-haspopup="grid"'), 'combobox'),
        isNull,
      );
    });

    test('id references inside a shadow root resolve in that shadow root', () {
      final host = render('<div></div>');
      final shadow = host.attachShadow(web.ShadowRootInit(mode: 'open'));
      shadow.innerHTML =
          '''
        <span id="fruit-label">Fruit</span>
        <input role="combobox" aria-labelledby="fruit-label" aria-expanded="true" aria-controls="fruits">
        <div role="listbox" id="fruits"><div role="option" aria-selected="false">Apple</div></div>'''
              .toJS;
      final input = shadow.querySelector('input')!;
      final list = shadow.querySelector('[role=listbox]')!;
      expect(danglingReferences(input), isEmpty);
      expect(popupOf(input, ['listbox']) == list, isTrue);
      expect(triggerOf(list) == input, isTrue);
      final lookalike = render('<div><span id="other"></span></div>');
      input.setAttribute('aria-describedby', 'other');
      final dangling = danglingReferences(input);
      expect(dangling, hasLength(1));
      expect(dangling.single.attribute, 'aria-describedby');
      expect(dangling.single.id, 'other');
      lookalike.remove();
    });

    test('a hand-made listbox passes when its styles hide an option, which arrows skip', () async {
      // Names that start alike, so typeahead has no single target and stays out of it.
      final root = render('''
        <div role="listbox" aria-label="Fruit">
          <div role="option" aria-selected="true" tabindex="0">Apple</div>
          <div role="option" aria-selected="false" tabindex="-1" style="display: none">Apricot</div>
          <div role="option" aria-selected="false" tabindex="-1">Avocado</div>
        </div>''');
      rove(
        root,
        '[role=option]:not([style])',
        onMove: selectOnly('[role=option]'),
      );
      expect(await problemsOf(root, 'listbox'), isNull);
    });

    test('a hand-made listbox passes when a stylesheet hides the group around options, which arrows skip', () async {
      final root = render('''
        <div>
        <style>.closed { display: none }</style>
        <div role="listbox" aria-label="Fruit">
          <div role="option" aria-selected="true" tabindex="0">Apple</div>
          <div class="closed"><div role="option" aria-selected="false" tabindex="-1">Apricot</div></div>
          <div role="option" aria-selected="false" tabindex="-1">Avocado</div>
        </div>
        </div>''');
      rove(
        root,
        '[role=listbox] > [role=option]',
        onMove: selectOnly('[role=option]'),
      );
      expect(await problemsOf(root, 'listbox'), isNull);
    });

    test('a hand-made toolbar passes when a stylesheet hides a control, which arrows skip', () async {
      final root = render('''
        <div>
        <style>.closed { display: none }</style>
        <div role="toolbar" aria-label="Format">
          <button tabindex="0">Bold</button>
          <span class="closed"><button tabindex="-1">Italic</button></span>
          <button tabindex="-1">Underline</button>
        </div>
        </div>''');
      rove(
        root,
        '[role=toolbar] > button',
        next: 'ArrowRight',
        previous: 'ArrowLeft',
      );
      expect(await problemsOf(root, 'toolbar'), isNull);
    });

    test('a native radio group passes when styles hide its first radio, which Tab skips', () async {
      final root = render('''
        <div role="radiogroup" aria-label="Size">
          <label style="display: none"><input type="radio" name="size" value="s">Small</label>
          <label><input type="radio" name="size" value="m">Medium</label>
        </div>''');
      expect(await problemsOf(root, 'radio-group'), isNull);
    });

    test('a native range input passes as a slider, right to left too', () async {
      for (final dir in ['ltr', 'rtl']) {
        final root = render(
          '<label dir="$dir">Volume <input type="range" min="0" max="10" value="5"></label>',
        );
        expect(
          await problemsOf(root.querySelector('input')!, 'slider'),
          isNull,
        );
        root.parentElement!.remove();
      }
    });

    test('a native radio group passes, its arrows moving and checking the next radio', () async {
      final root = render('''
        <div role="radiogroup" aria-label="Size">
          <label><input type="radio" name="size" value="s" checked>Small</label>
          <label><input type="radio" name="size" value="m" disabled>Medium</label>
          <label><input type="radio" name="size" value="l">Large</label>
        </div>''');
      expect(await problemsOf(root, 'radio-group'), isNull);
    });

    test('arrows on a native range input stay on its steps, and step any moves a hundredth', () async {
      final root = render('''<div>
        <input id="steps" type="range" min="0" max="10" step="3" value="6">
        <input id="any" type="range" min="0" max="1" step="any" value="0.5">
      </div>''');
      final steps = root.querySelector('#steps')! as web.HTMLInputElement;
      steps.focus();
      await pressKeys(web.document, ['ArrowRight', 'ArrowRight']);
      expect(steps.value, '9');
      await pressKeys(web.document, ['End']);
      expect(steps.value, '9');
      final any = root.querySelector('#any')! as web.HTMLInputElement;
      any.focus();
      await pressKeys(web.document, ['ArrowRight']);
      expect(any.value, '0.51');
    });

    test('arrows on a native radio click the next one it can see, so the click can be cancelled', () async {
      final root = render('''<div>
        <input type="radio" name="size" value="s" checked>
        <input type="radio" name="size" value="m" style="visibility: hidden">
        <input type="radio" name="size" value="l">
      </div>''');
      final radios = all(root, 'input');
      final small = radios[0] as web.HTMLInputElement;
      final large = radios[2];
      final clicked = <String>[];
      onClick(root, (event) {
        clicked.add((event.target! as web.HTMLInputElement).value);
        event.preventDefault();
      });
      small.focus();
      await pressKeys(web.document, ['ArrowDown']);
      expect(clicked, ['l']);
      expect(web.document.activeElement == large, isTrue);
      expect(small.checked, isTrue);
    });

    test('a hand-made listbox passes when the slot it renders an option in is hidden', () async {
      final root = render('''<div role="listbox" aria-label="Fruit">
        <div role="option" aria-selected="true" tabindex="0">Apple</div>
        <div role="option" aria-selected="false" tabindex="-1" slot="closed">Apricot</div>
        <div role="option" aria-selected="false" tabindex="-1">Avocado</div>
      </div>''');
      root.attachShadow(web.ShadowRootInit(mode: 'open')).innerHTML =
          '<slot></slot><slot name="closed" style="display: none"></slot>'.toJS;
      rove(
        root,
        '[role=option]:not([slot])',
        onMove: selectOnly('[role=option]'),
      );
      expect(await problemsOf(root, 'listbox'), isNull);
    });

    test('a hand-made dialog that keeps Tab inside and leaves the page usable passes without aria-modal', () async {
      final root = render('''<div>
        <main><button id="opener" aria-haspopup="dialog" aria-expanded="true" aria-controls="box">Open</button></main>
        <aside inert>A closed panel</aside>
        <div id="box" role="dialog" aria-label="Box"><button id="one">One</button><button id="two">Two</button></div>
      </div>''');
      final box = root.querySelector('#box')! as web.HTMLElement;
      final opener = root.querySelector('#opener')! as web.HTMLElement;
      onKey(box, (event) {
        if (event.key == 'Escape') {
          box.setAttribute('hidden', '');
          opener.setAttribute('aria-expanded', 'false');
          opener.focus();
        }
      });
      onClick(opener, (_) {
        box.removeAttribute('hidden');
        opener.setAttribute('aria-expanded', 'true');
        (root.querySelector('#one')! as web.HTMLElement).focus();
      });
      expect(await problemsOf(trapTab(root), 'dialog'), isNull);
    });

    // A browser moves focus to the body when the focused element is hidden,
    // so Escape moves it on to the page's next control, as a real dialog does.
    test('a dialog with no trigger that leaves the page beside it usable passes without aria-modal', () async {
      final root = render('''<div>
        <aside inert>A closed panel</aside>
        <main>
          <p>The page</p>
          <div id="box" role="dialog" aria-label="Box"><button id="one">One</button><button id="two">Two</button></div>
          <button id="after">After</button>
        </main>
      </div>''');
      final box = root.querySelector('#box')! as web.HTMLElement;
      onKey(box, (event) {
        if (event.key == 'Escape') {
          box.setAttribute('hidden', '');
          (root.querySelector('#after')! as web.HTMLElement).focus();
        }
      });
      (root.querySelector('#one')! as web.HTMLElement).focus();
      expect(await problemsOf(root, 'dialog'), isNull);
    });

    test('a hand-made checkbox group passes with a hidden native input beside its checkboxes', () async {
      final group = web.document.body!.appendChild(
        web.document.createElement('div'),
      ) as web.HTMLElement;
      group.innerHTML =
          '''<div role="group" aria-label="Toppings">
        <button role="checkbox" aria-checked="true" aria-label="Cheese"></button>
        <input type="checkbox" checked aria-hidden="true" tabindex="-1">
      </div>'''
              .toJS;
      final cheese = group.querySelector('button')!;
      onClick(
        cheese,
        (_) => cheese.setAttribute(
          'aria-checked',
          '${cheese.getAttribute('aria-checked') != 'true'}',
        ),
      );
      expect(await problemsOf(group, 'checkbox'), isNull);
    });
  });

  group('broken markup fails', () {
    tearDown(() => web.document.body!.textContent = '');

    test(
      "a listbox whose arrows don't move past an option its styles hide",
      () async {
        final root = render('''
        <div role="listbox" aria-label="Fruit">
          <div role="option" aria-selected="true" tabindex="0">Apple</div>
          <div role="option" aria-selected="false" tabindex="-1" style="display: none">Apricot</div>
          <div role="option" aria-selected="false" tabindex="-1">Avocado</div>
        </div>''');
        expect(await problemsOf(root, 'listbox'), contains('ArrowDown'));
      },
    );

    test(
      'a tree branch whose group its styles hide, without aria-expanded',
      () async {
        final root = render('''
        <div role="tree" aria-label="Files">
          <div role="treeitem" tabindex="0">src
            <div role="group" style="display: none"><div role="treeitem" tabindex="-1">index.ts</div></div>
          </div>
        </div>''');
        expect(
          await problemsOf(root, 'tree'),
          contains('has child items but no aria-expanded'),
        );
      },
    );

    for (final (name, page, backdrop) in [
      (
        'with its trigger',
        '<button aria-haspopup="dialog" aria-expanded="true" aria-controls="box">Open</button>',
        '',
      ),
      ('with what sits beside it', '<p>The page</p>', ''),
      ('behind a backdrop beside it', '<p>The page</p>', '<div></div>'),
    ]) {
      test(
        'a dialog that makes the page behind it inert, $name, without aria-modal',
        () async {
          final root = render('''<div>
          <main inert>$page</main>
          <div>$backdrop<div id="box" role="dialog" aria-label="Box"><button id="one">One</button><button id="two">Two</button></div></div>
        </div>''');
          expect(
            await problemsOf(trapTab(root), 'dialog'),
            contains('is modal but has no aria-modal="true"'),
          );
        },
      );
    }

    // A browser moves focus to the body when the focused element is hidden,
    // so Escape moves it on to a control after the dialog, as a real dialog does.
    test('a modal dialog whose Tab keeps focus where it is', () async {
      final root = render('''<div>
        <div role="dialog" aria-modal="true" aria-label="Box"><button id="one">One</button><button id="two">Two</button></div>
        <button id="after">After</button>
      </div>''');
      final box = root.querySelector('[role=dialog]')!;
      onKey(box, (event) {
        if (event.key == 'Tab') event.preventDefault();
        if (event.key == 'Escape') {
          box.setAttribute('hidden', '');
          (root.querySelector('#after')! as web.HTMLElement).focus();
        }
      });
      (root.querySelector('#one')! as web.HTMLElement).focus();
      final error = await problemsOf(root, 'dialog');
      expect(
        error,
        contains(
          'checkPattern found 2 problems with the dialog pattern:\n- div[role=dialog]: Tab keeps focus on button#one',
        ),
      );
      expect(
        error,
        contains('- div[role=dialog]: Shift+Tab keeps focus on button#one'),
      );
    });

    test('a separate popover must still close on Escape', () async {
      final root = render(
        '''
        <div><input role="combobox" aria-label="Date" aria-expanded="true" aria-controls="dates" aria-haspopup="grid">
        <div popover style="display:block"><div role="grid" id="dates" aria-label="Dates">
        <div role="row"><div role="gridcell">1</div></div></div></div></div>''',
      );
      expect(
        await problemsOf(root, 'combobox'),
        contains('Escape should close its popup'),
      );
    });

    test('a combobox with a grid popup and no aria-haspopup', () async {
      expect(
        await problemsOf(gridCombobox(''), 'combobox'),
        contains(
          'checkPattern found 1 problem with the combobox pattern:\n- input[role=combobox]: controls a grid, so it has aria-haspopup="grid"',
        ),
      );
    });

    test('an accordion header button with no name', () async {
      final root = render('''
        <div>
          <h3><button type="button" aria-expanded="false" aria-controls="panel"></button></h3>
          <div id="panel" hidden>Ships in a day.</div>
        </div>''');
      final button = root.querySelector('button')!;
      onClick(button, (_) {
        final expanded = button.getAttribute('aria-expanded') == 'true';
        button.setAttribute('aria-expanded', '${!expanded}');
        final panel = root.querySelector('#panel')!;
        if (expanded) {
          panel.setAttribute('hidden', '');
        } else {
          panel.removeAttribute('hidden');
        }
      });
      expect(
        await problemsOf(root, 'accordion'),
        contains(
          'checkPattern found 1 problem with the accordion pattern:\n- button: has no accessible name',
        ),
      );
    });

    test('a tablist with two tab stops', () async {
      final root = render('''
        <div>
          <div role="tablist" aria-label="Settings">
            <button role="tab" id="tab-a" aria-selected="true" aria-controls="panel-a" tabindex="0">Account</button>
            <button role="tab" id="tab-b" aria-selected="false" aria-controls="panel-b" tabindex="0">Password</button>
          </div>
          <div role="tabpanel" id="panel-a" aria-labelledby="tab-a">Account panel</div>
          <div role="tabpanel" id="panel-b" aria-labelledby="tab-b" hidden>Password panel</div>
        </div>''');
      rove(
        root.querySelector('[role=tablist]')! as web.HTMLElement,
        '[role=tab]',
        next: 'ArrowRight',
        previous: 'ArrowLeft',
        onMove: selectOnly('[role=tab]'),
      );
      expect(
        await problemsOf(root, 'tabs'),
        contains(
          'checkPattern found 1 problem with the tabs pattern:\n- div[role=tablist]: has 2 tab stops (button#tab-a[role=tab], button#tab-b[role=tab]); a composite has one',
        ),
      );
    });

    test('a listbox option without aria-selected', () async {
      // Names that start alike, so typeahead has no single target and stays out of it.
      final root = render('''
        <div role="listbox" aria-label="Fruit">
          <div role="option" id="apple" aria-selected="true" tabindex="0">Apple</div>
          <div role="option" id="apricot" tabindex="-1">Apricot</div>
          <div role="option" id="avocado" aria-selected="false" tabindex="-1">Avocado</div>
        </div>''');
      rove(root, '[role=option]', onMove: selectOnly('[role=option]'));
      expect(
        await problemsOf(root, 'listbox'),
        contains(
          'checkPattern found 1 problem with the listbox pattern:\n- div#apricot[role=option]: has no aria-selected',
        ),
      );
    });

    test('an aria-controls that points nowhere', () async {
      final root = render('''
        <div>
          <button type="button" aria-expanded="true" aria-controls="details">Details</button>
          <div id="detail">More about it.</div>
        </div>''');
      final button = root.querySelector('button')!;
      onClick(
        button,
        (_) => button.setAttribute(
          'aria-expanded',
          '${button.getAttribute('aria-expanded') != 'true'}',
        ),
      );
      expect(
        await problemsOf(root, 'disclosure'),
        contains(
          'checkPattern found 1 problem with the disclosure pattern:\n- button "Details": aria-controls points at "details", which isn\'t in the page',
        ),
      );
    });

    test('a read-only switch that Space still toggles', () async {
      final button = render(
        '<button type="button" role="switch" aria-checked="true" aria-readonly="true">Encrypt backups</button>',
      );
      onClick(
        button,
        (_) => button.setAttribute(
          'aria-checked',
          '${button.getAttribute('aria-checked') != 'true'}',
        ),
      );
      expect(
        await problemsOf(button, 'switch'),
        contains(
          'checkPattern found 1 problem with the switch pattern:\n- button[role=switch] "Encrypt backups": Space changed aria-checked from "true", but aria-readonly="true" says it can\'t change',
        ),
      );
    });

    test('a read-only slider whose arrows still move it', () async {
      final thumb = render(
        '<div role="slider" tabindex="0" aria-label="Volume" aria-readonly="true" aria-valuenow="30"></div>',
      );
      onKey(thumb, (event) {
        if (event.key == 'ArrowRight') {
          thumb.setAttribute('aria-valuenow', '31');
        }
      });
      expect(
        await problemsOf(thumb, 'slider'),
        contains(
          'ArrowRight changed the value from 30 to 31, but aria-readonly="true" says it can\'t change',
        ),
      );
    });

    web.HTMLElement readOnlyRadios(void Function(web.HTMLElement) onMove) {
      final root = render(
        '''<div role="radiogroup" aria-label="Size" aria-readonly="true">
        <div role="radio" aria-checked="true" tabindex="0">Small</div>
        <div role="radio" aria-checked="false" tabindex="-1">Medium</div>
      </div>''',
      );
      rove(root, '[role=radio]', onMove: onMove);
      return root;
    }

    test('a read-only radio group whose arrows still check', () async {
      late final web.HTMLElement root;
      root = readOnlyRadios((item) {
        for (final radio in all(root, '[role=radio]')) {
          radio.setAttribute('aria-checked', '${radio == item}');
        }
      });
      expect(
        await problemsOf(root, 'radio-group'),
        contains(
          '[role=radio] "Medium": ArrowDown checked it, but the group\'s aria-readonly="true" says it can\'t change',
        ),
      );
    });

    test('a read-only radio group whose arrows clear its radio', () async {
      late final web.HTMLElement root;
      root = readOnlyRadios((_) {
        for (final radio in all(root, '[role=radio]')) {
          radio.setAttribute('aria-checked', 'false');
        }
      });
      expect(
        await problemsOf(root, 'radio-group'),
        contains(
          '[role=radio] "Small": ArrowDown unchecked it, but the group\'s aria-readonly="true" says it can\'t change',
        ),
      );
    });

    test('a disclosure button with no name', () async {
      final button = render(
        '<button type="button" aria-expanded="false"></button>',
      );
      onClick(
        button,
        (_) => button.setAttribute(
          'aria-expanded',
          '${button.getAttribute('aria-expanded') != 'true'}',
        ),
      );
      expect(
        await problemsOf(button, 'disclosure'),
        contains(
          'checkPattern found 1 problem with the disclosure pattern:\n- button: has no accessible name',
        ),
      );
    });

    test("arrows that don't move", () async {
      final root = render('''
        <div role="listbox" aria-label="Fruit">
          <div role="option" id="apple" aria-selected="true" tabindex="0">Apple</div>
          <div role="option" id="banana" aria-selected="false" tabindex="-1">Banana</div>
        </div>''');
      expect(
        await problemsOf(root, 'listbox'),
        contains(
          'div#apple[role=option]: ArrowDown should move focus to the next option, div#banana[role=option], but focus stayed (APG listbox).',
        ),
      );
    });

    test("arrows that don't swap right to left", () async {
      final root = render('''
        <div dir="rtl">
          <div role="tablist" aria-label="Settings">
            <button role="tab" id="tab-a" aria-selected="true" aria-controls="panel" tabindex="0">Account</button>
            <button role="tab" id="tab-b" aria-selected="false" tabindex="-1">Password</button>
            <button role="tab" id="tab-c" aria-selected="false" tabindex="-1">Billing</button>
          </div>
          <div role="tabpanel" id="panel" aria-labelledby="tab-a">Panel</div>
        </div>''');
      rove(
        root.querySelector('[role=tablist]')! as web.HTMLElement,
        '[role=tab]',
        next: 'ArrowRight',
        previous: 'ArrowLeft',
      );
      expect(
        await problemsOf(root, 'tabs'),
        contains(
          'button#tab-a[role=tab]: ArrowLeft should move focus to the next tab',
        ),
      );
    });

    test('a key that drops focus to the body', () async {
      final root = render('''
        <div role="radiogroup" aria-label="Size">
          <button role="radio" aria-checked="true" tabindex="0">Small</button>
          <button role="radio" aria-checked="false" tabindex="-1">Large</button>
        </div>''');
      onKey(root, (event) {
        if (event.key.startsWith('Arrow')) {
          (event.target! as web.Element).remove();
        }
      });
      expect(
        await problemsOf(root, 'radio-group'),
        contains(
          '- button[role=radio] "Small": after ArrowDown, focus fell to the body',
        ),
      );
    });

    test('one error lists every problem', () async {
      final root = render('''
        <div role="listbox">
          <div role="option" tabindex="0">Apple</div>
          <button role="option" tabindex="0">Banana</button>
        </div>''');
      final message = await problemsOf(root, 'listbox');
      expect(message, contains('- div[role=listbox]: has no accessible name'));
      expect(
        message,
        contains('- div[role=option] "Apple": has no aria-selected'),
      );
      expect(message, contains('- div[role=listbox]: has 2 tab stops'));
    });

    test("a pattern it doesn't support yet says which it does", () async {
      expect(
        await problemsOf(render('<div role="grid"></div>'), 'grid'),
        startsWith(
          'checkPattern doesn\'t support "grid" yet. It supports listbox, menu, menubar, tabs, radio-group',
        ),
      );
    });
  });
}
