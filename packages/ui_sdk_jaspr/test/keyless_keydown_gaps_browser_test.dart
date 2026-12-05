@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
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

// GAP-RENDERER (docs/parity/menus.md, keyless-keydown-everywhere): these
// components' key handlers cast the event to a KeyboardEvent and read `key`,
// `shiftKey` and the like as non-null, so a keyless keydown or keyup throws a
// TypeError. Remove a name once its handlers tolerate a keyless event.
void main() {
  // keyless-keydown-everywhere.test.ts: Chrome's autofill sends a field a
  // keydown with no key, which bubbles through every part around it.
  for (final MapEntry(key: name, value: build) in _cases.entries) {
    for (final open in [false, true]) {
      final state = open ? 'open' : 'as it starts';
      testClient('$name, $state: a keydown with no key throws nothing', (
        tester,
      ) async {
        final (component, opener) = build();
        tester.pumpComponent(div(id: 'sweep', [component]));
        await pumpEventQueue();
        if (open) {
          opener?.call();
          await pumpEventQueue();
        }
        final errors = <String>[];
        final onError = ((web.ErrorEvent event) {
          event.preventDefault();
          errors.add('${event.message}');
        }).toJS;
        web.window.addEventListener('error', onError);
        try {
          final parts = web.document.querySelectorAll('#sweep *');
          var sent = 0;
          for (var i = 0; i < parts.length; i++) {
            final el = parts.item(i) as web.Element;
            // Autofill never fills editable text.
            if (el.closest('[contenteditable]') != null) continue;
            for (final type in ['keydown', 'keyup']) {
              el.dispatchEvent(
                web.Event(type, web.EventInit(bubbles: true, cancelable: true)),
              );
              sent++;
            }
          }
          await pumpEventQueue();
          expect(sent, greaterThan(0));
        } finally {
          web.window.removeEventListener('error', onError);
        }
        expect(errors, isEmpty);
      });
    }
  }
}
