@TestOn('browser')
library;

// Ports of upstream slot-roles.test.ts and name-check-hidden.test.ts: the
// development checks of the roles, ARIA, focus and names parts render with.
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/src/slot_checks.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

// Each case renders a component and returns what opens it, if anything.
typedef _Case = (Component, void Function()?) Function();

const _options = [SelectOption('one', 'One'), SelectOption('two', 'Two')];

final _cases = <String, _Case>{
  'menu': () {
    final c = SdkMenuController(const [
      MenuEntry('copy', 'Copy', shortcut: 'mod+c'),
      MenuEntry(
        'more',
        'More',
        kind: MenuEntryKind.submenu,
        children: [MenuEntry('paste', 'Paste')],
      ),
    ]);
    return (
      SdkMenu(id: 'menu', label: 'Menu', controller: c),
      () => c.setOpen(true),
    );
  },
  'context menu': () {
    final c = SdkMenuController(const [MenuEntry('copy', 'Copy')]);
    return (
      SdkMenu(id: 'ctx', label: 'Area', controller: c, contextTrigger: true),
      () => c.setOpen(true),
    );
  },
  'menubar': () {
    final file = SdkMenuController(const [MenuEntry('new', 'New')]);
    return (
      SdkMenubar(
        id: 'bar',
        label: 'Main',
        controller: MenubarController([
          MenubarEntry('file', 'File', file),
          MenubarEntry(
            'edit',
            'Edit',
            SdkMenuController(const [MenuEntry('copy', 'Copy')]),
          ),
        ]),
      ),
      () => file.setOpen(true),
    );
  },
  'navigation menu': () {
    final c = NavigationMenuController(const [
      NavigationItem(
        'learn',
        'Learn',
        links: [NavigationLink('docs', 'Docs', '#docs')],
      ),
      NavigationItem('blog', 'Blog', href: '#blog'),
    ]);
    return (
      SdkNavigationMenu(
        id: 'nav',
        label: 'Main',
        controller: c,
        sharedViewport: true,
      ),
      () => c.setValue('learn'),
    );
  },
  'tabs': () => (
    SdkTabs(
      id: 'tabs',
      label: 'Tabs',
      controller: TabsController(['a', 'b']),
      tabLabel: (v) => v,
      panel: (v) => .text(v),
    ),
    null,
  ),
  'popover': () {
    final c = PopoverController<void, void>();
    return (
      SdkPopover<void, void>(
        id: 'pop',
        label: 'Pop',
        trigger: 'Open',
        triggerShortcut: 'mod+p',
        showShortcut: true,
        controller: c,
        content: (_) => button([.text('Inside')]),
      ),
      () => c.open(),
    );
  },
  'tooltip': () {
    final c = TooltipController<void>();
    return (
      SdkTooltip<void>(
        id: 'tip',
        trigger: 'Save',
        message: 'Save',
        controller: c,
      ),
      () => c.open(),
    );
  },
  'dialog': () {
    final c = DialogController<void, void>();
    return (
      SdkDialog<void, void>(
        id: 'dlg',
        title: 'Dialog',
        trigger: 'Open',
        controller: c,
        content: (_) => input(id: 'dlg-field'),
      ),
      () => c.open(),
    );
  },
  'drawer': () {
    final c = DrawerController<void, void>();
    return (
      SdkDrawer<void, void>(
        id: 'drw',
        title: 'Drawer',
        trigger: 'Open',
        controller: c,
        content: (_) => button([.text('Inside')]),
      ),
      () => c.open(),
    );
  },
  'select': () {
    final c = SelectController(_options);
    return (
      SdkSelect(
        id: 'sel',
        label: 'Select',
        placeholder: 'Choose',
        controller: c,
      ),
      () => c.open(),
    );
  },
  'combobox': () {
    final c = ComboboxController(_options);
    return (
      SdkCombobox(id: 'combo', label: 'Combo', controller: c),
      () => c.show(),
    );
  },
  'command': () => (
    SdkCommand(
      id: 'cmd',
      label: 'Commands',
      controller: CommandController(const [
        CommandItem('copy', 'Copy'),
        CommandItem('save', 'Save'),
      ]),
    ),
    null,
  ),
  'listbox': () => (
    SdkListbox(
      id: 'list',
      label: 'List',
      controller: ListboxController(_options),
    ),
    null,
  ),
  'tree': () => (
    SdkTree(
      id: 'tree',
      labelledBy: 'tree-label',
      controller: TreeController([
        TreeItem('a', 'A', children: [TreeItem('b', 'B')]),
      ]),
    ),
    null,
  ),
  'accordion': () {
    final c = AccordionController(['x', 'y']);
    return (
      SdkAccordion(
        id: 'acc',
        controller: c,
        triggerBuilder: (v, _) => .text(v),
        panelBuilder: (v) => .text(v),
      ),
      null,
    );
  },
  'slider': () => (
    SdkSlider(
      id: 'slider',
      controller: SliderController(),
      thumbLabel: (_) => 'Volume',
    ),
    null,
  ),
  'toggle group': () => (
    SdkToggleGroup(
      id: 'toggles',
      label: 'Toggles',
      controller: ToggleGroupController(const [
        ToggleItem('b', 'Bold'),
        ToggleItem('i', 'Italic'),
      ]),
    ),
    null,
  ),
  'checkbox group': () => (
    SdkCheckboxGroup(
      id: 'checks',
      label: 'Checks',
      parentLabel: 'All',
      controller: CheckboxGroupController(const [
        CheckboxChoice('a', 'A'),
        CheckboxChoice('b', 'B'),
      ]),
    ),
    null,
  ),
  'toolbar': () => (
    SdkToolbar(
      id: 'tools',
      label: 'Tools',
      controller: ToolbarController(const [
        ToolbarItem.button('cut', 'Cut'),
        ToolbarSeparator(),
        ToolbarItem.button('copy', 'Copy'),
      ]),
    ),
    null,
  ),
  'otp input': () => (
    SdkOtpInput(id: 'otp', label: 'Code', controller: OtpController()),
    null,
  ),
  'date input': () => (
    SdkDateInput(id: 'due', label: 'Due', controller: DateInputController()),
    null,
  ),
  'date picker': () => (
    SdkDatePicker(
      id: 'period',
      label: 'Period',
      controller: DatePickerController(),
    ),
    null,
  ),
  'scroll area': () => (
    SdkScrollArea(
      id: 'scroll',
      label: 'Log',
      controller: ScrollAreaController(),
      height: 50,
      content: div(attributes: {'style': 'height:200px'}, []),
    ),
    null,
  ),
};

void main() {
  late List<String> warnings;
  setUp(() {
    warnings = [];
    SdkDevtools.output = warnings.add;
  });
  tearDown(() {
    SdkDevtools.output = null;
    web.document.body!.innerHTML = ''.toJS;
  });

  group('slot-roles', () {
    testClient('checks the element can take focus the way the slot says', (
      tester,
    ) async {
      tester.pumpComponent(
        div([
          SdkDomPart(
            slot: 'native',
            tag: 'button',
            focus: 'native',
            component: 'buttons',
            children: [.text('OK')],
          ),
          SdkDomPart(
            slot: 'native',
            tag: 'div',
            focus: 'native',
            component: 'buttons',
            children: [.text('Div')],
          ),
          SdkDomPart(
            slot: 'roving',
            tag: 'div',
            focus: 'roving',
            component: 'buttons',
            attributes: const {'role': 'tab', 'aria-selected': 'false'},
            children: [.text('A')],
          ),
          SdkDomPart(
            slot: 'stop',
            tag: 'div',
            focus: 'roving',
            component: 'buttons',
            attributes: const {
              'role': 'tab',
              'tabindex': '-1',
              'aria-selected': 'false',
            },
            children: [.text('B')],
          ),
        ]),
      );
      await pumpEventQueue();
      expect(warnings, [
        contains(
          'the "native" part\'s focus is "native", but a <div> doesn\'t take focus on its own',
        ),
        contains(
          'the "roving" part\'s focus is "roving", but its <div> has no tabindex',
        ),
      ]);
    });

    testClient(
      "doesn't ask a part that can't take focus now for a tabindex, like a disabled list's option",
      (tester) async {
        final controller = ListboxController(_options, disabled: true);
        tester.pumpComponent(
          div([
            SdkListbox(id: 'fruit', label: 'Fruit', controller: controller),
            div(
              attributes: const {'aria-disabled': 'true'},
              [
                SdkDomPart(
                  slot: 'item',
                  tag: 'div',
                  focus: 'roving',
                  component: 'listbox',
                  attributes: const {
                    'role': 'option',
                    'aria-selected': 'false',
                  },
                  children: [.text('Apple')],
                ),
              ],
            ),
          ]),
        );
        await pumpEventQueue();
        checkRenderedRoles(web.document.body!);
        expect(warnings, isEmpty);
      },
    );

    for (final MapEntry(key: name, value: build) in _cases.entries) {
      testClient("every component's slots meet what their roles need: $name", (
        tester,
      ) async {
        final (component, opener) = build();
        tester.pumpComponent(div([component]));
        await pumpEventQueue();
        opener?.call();
        await pumpEventQueue();
        checkRenderedRoles(web.document.body!, component: name);
        expect(warnings, isEmpty);
      });
    }

    testClient(
      "an app's role over a part's own, or ARIA its role doesn't take, warns once",
      (tester) async {
        Component pressable() => SdkButton(
          tag: 'div',
          attributes: const {'role': 'switch', 'aria-selected': 'true'},
          builder: (_) => .text('Go'),
        );
        tester.pumpComponent(div([pressable(), pressable()]));
        await pumpEventQueue();
        expect(warnings, [
          contains(
            'the "button" part declares its role, and its `attrs` writes one too',
          ),
          contains(
            'the "button" part is a button, which doesn\'t take `aria-selected`',
          ),
        ]);
      },
    );

    testClient('is silent in a release build', (tester) async {
      SdkDevtools.debugBuildOverride = false;
      addTearDown(() => SdkDevtools.debugBuildOverride = null);
      tester.pumpComponent(
        SdkButton(
          tag: 'div',
          attributes: const {'role': 'switch', 'aria-selected': 'true'},
          builder: (_) => .text('Go'),
        ),
      );
      await pumpEventQueue();
      expect(warnings, isEmpty);
    });
  });

  group('name-check-hidden', () {
    Future<int> warningsFor(web.Element el) async {
      checkName(el, 'Meter', component: 'meter');
      await pumpEventQueue();
      return warnings.length;
    }

    test('a part hidden from assistive tech needs no name', () async {
      final button = web.document.body!.appendChild(
        web.document.createElement('button'),
      ) as web.Element;
      button.setAttribute('aria-label', 'Context: 23% used');
      final meter =
          button.appendChild(web.document.createElement('div')) as web.Element;
      meter.setAttribute('role', 'meter');
      meter.setAttribute('aria-hidden', 'true');
      expect(await warningsFor(meter), 0);
    });

    test('an unnamed part still warns', () async {
      final meter = web.document.body!.appendChild(
        web.document.createElement('div'),
      ) as web.Element;
      meter.setAttribute('role', 'meter');
      expect(await warningsFor(meter), 1);
    });
  });
}
