@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

const _items = [SelectOption('ada', 'Ada'), SelectOption('alan', 'Alan')];

// Ports of upstream popup-close-by-options, tooltip labelling, hover card
// mounting and the alignment cases that need a renderer.
void main() {
  // A primitive whose open state its owner's options hand it.
  final popups = <String, Component Function(bool open, void Function(bool))>{
    'autocomplete': (open, complete) => SdkPrimitive(
      definition: autocompletePrimitive,
      options: SdkAutocompleteOptions.declarative(
        id: 'autocomplete',
        items: _items,
        open: open,
      ),
      builder: (_) => SdkAutocompletePart(onOpenChangeComplete: complete),
    ),
    'combobox': (open, complete) => SdkPrimitive(
      definition: comboboxPrimitive,
      options: SdkComboboxOptions.declarative(
        id: 'combobox',
        items: _items,
        open: open,
      ),
      builder: (_) => SdkComboboxPart(onOpenChangeComplete: complete),
    ),
    'menu': (open, complete) => SdkPrimitive(
      definition: menuPrimitive,
      options: SdkMenuOptions.declarative(
        id: 'menu',
        items: const [MenuEntry('copy', 'Copy'), MenuEntry('paste', 'Paste')],
        open: open,
      ),
      builder: (_) => SdkMenuPart(onOpenChangeComplete: complete),
    ),
    'popover': (open, complete) => SdkPrimitive(
      definition: popoverPrimitive,
      options: SdkPopoverOptions.declarative(
        id: 'popover',
        open: open,
        onOpenChangeComplete: complete,
      ),
      builder: (instance) {
        final props = const PopoverTriggerProps('popover-opener');
        return div([
          SdkDomPart(
            slot: 'trigger',
            tag: 'button',
            id: 'popover-opener',
            attributes: const {'type': 'button'},
            events: {
              'click': (_) => instance.parts.trigger.resolve(props).press(),
            },
            children: [Component.text('Open')],
          ),
          SdkPopoverPart(
            label: 'Details',
            children: [
              p(id: 'popover-body', [Component.text('Body')]),
            ],
          ),
        ]);
      },
    ),
    'select': (open, complete) => SdkPrimitive(
      definition: selectPrimitive,
      options: SdkSelectOptions.declarative(
        id: 'select',
        items: _items,
        placeholder: 'Pick',
        open: open,
      ),
      builder: (_) => SdkSelectPart(onOpenChangeComplete: complete),
    ),
  };
  bool shown(web.Element? el) => el != null && el.checkVisibility();
  // The popup surfaces each kind renders.
  List<web.Element> surfaces() {
    final nodes = web.document.querySelectorAll(
      '[role=listbox],[role=menu],[role=dialog],#popover-body',
    );
    return [
      for (var i = 0; i < nodes.length; i++) nodes.item(i)! as web.Element,
    ];
  }

  for (final MapEntry(key: name, value: popup) in popups.entries) {
    testClient(
      '$name closed by options it follows leaves the page and reports it',
      (tester) async {
        final completed = <bool>[];
        var open = false;
        late void Function(void Function()) update;
        tester.pumpComponent(
          StatefulBuilder(
            builder: (_, setState) {
              update = setState;
              return popup(open, completed.add);
            },
          ),
        );
        await pumpEventQueue();
        update(() => open = true);
        await pumpEventQueue();
        await Future<void>.delayed(Duration.zero);
        expect(surfaces().any(shown), isTrue, reason: '$name opened');
        update(() => open = false);
        await pumpEventQueue();
        await Future<void>.delayed(Duration.zero);
        await pumpEventQueue();
        expect(surfaces().where(shown), isEmpty, reason: '$name left');
        expect(completed.where((open) => !open), [false]);
      },
    );
  }

  testClient('a tooltip describes its trigger, from the first render', (
    tester,
  ) async {
    tester.pumpComponent(
      SdkTooltip(
        id: 't',
        trigger: 'Save',
        message: 'Save the file',
        controller: TooltipController<void>(),
      ),
    );
    await pumpEventQueue();
    final trigger = web.document.getElementById('t-trigger')!;
    expect(trigger.getAttribute('aria-describedby'), 't');
    expect(trigger.hasAttribute('aria-labelledby'), isFalse);
    expect(web.document.getElementById('t')?.getAttribute('role'), 'tooltip');
  });

  testClient('type label names the trigger instead', (tester) async {
    tester.pumpComponent(
      SdkTooltip(
        id: 't',
        trigger: '',
        message: 'Save',
        namesTrigger: true,
        controller: TooltipController<void>(),
      ),
    );
    await pumpEventQueue();
    final trigger = web.document.getElementById('t-trigger')!;
    expect(trigger.getAttribute('aria-labelledby'), 't');
    expect(trigger.hasAttribute('aria-describedby'), isFalse);
  });

  testClient(
    'the content is always present, hidden while closed, so the reference resolves',
    (tester) async {
      final c = TooltipController<void>();
      tester.pumpComponent(
        SdkTooltip(id: 't', trigger: 'Save', message: 'Save it', controller: c),
      );
      await pumpEventQueue();
      final content = web.document.getElementById('t')!;
      expect(content.getAttribute('role'), 'tooltip');
      expect(content.textContent, contains('Save it'));
      expect(content.checkVisibility(), isFalse);
      c.open();
      await pumpEventQueue();
      expect(web.document.getElementById('t'), same(content));
      expect(content.checkVisibility(), isTrue);
    },
  );

  testClient('a shortcut hint reaches the trigger as aria-keyshortcuts', (
    tester,
  ) async {
    tester.pumpComponent(
      SdkTooltip(
        id: 't',
        trigger: 'Save',
        message: 'Save',
        shortcut: 'mod+s',
        controller: TooltipController<void>(),
      ),
    );
    await pumpEventQueue();
    expect(
      web.document
          .getElementById('t-trigger')!
          .getAttribute('aria-keyshortcuts'),
      matches(RegExp(r'^(Meta|Control)\+S$')),
    );
  });

  testClient(
    'the trigger never writes open attributes, which a menu or popover trigger it\'s composed with owns',
    (tester) async {
      tester.pumpComponent(
        SdkTooltip(
          id: 't',
          trigger: 'Save',
          message: 'Save',
          controller: TooltipController<void>(initialOpen: true),
        ),
      );
      await pumpEventQueue();
      final trigger = web.document.getElementById('t-trigger')!;
      expect(web.document.getElementById('t')!.hasAttribute('data-open'), true);
      expect(trigger.hasAttribute('data-open'), isFalse);
      expect(trigger.hasAttribute('data-closed'), isFalse);
      expect(trigger.hasAttribute('aria-expanded'), isFalse);
    },
  );

  testClient('the content exists only while open, unless kept mounted', (
    tester,
  ) async {
    final card = HoverCardController<void>();
    final kept = HoverCardController<void>();
    tester.pumpComponent(
      div([
        SdkHoverCard(
          id: 'h',
          href: '#h',
          trigger: 'Profile',
          controller: card,
          content: (_) => span(id: 'h-body', [Component.text('Card')]),
        ),
        SdkHoverCard(
          id: 'k',
          href: '#k',
          trigger: 'Kept',
          keepMounted: true,
          controller: kept,
          content: (_) => span(id: 'k-body', [Component.text('Card')]),
        ),
      ]),
    );
    await pumpEventQueue();
    expect(web.document.getElementById('h-body'), isNull);
    expect(web.document.getElementById('k-body'), isNotNull);
    card.open();
    await pumpEventQueue();
    expect(web.document.getElementById('h-body'), isNotNull);
  });

  testClient('report when opening and closing finish, without a DOM at once', (
    tester,
  ) async {
    final complete = <bool>[];
    final menu = SdkMenuController(const [MenuEntry('copy', 'Copy')]);
    tester.pumpComponent(
      SdkMenu(
        id: 'f',
        label: 'File',
        controller: menu,
        onOpenChangeComplete: complete.add,
      ),
    );
    await pumpEventQueue();
    menu.setOpen(true);
    await pumpEventQueue();
    menu.setOpen(false);
    await pumpEventQueue();
    expect(complete, [true, false]);
  });

  testClient('scroll only as far as it takes to show the selected tab', (
    tester,
  ) async {
    final tabs = TabsController([for (var i = 0; i < 12; i++) 'tab$i']);
    tester.pumpComponent(
      div([
        Component.element(
          tag: 'style',
          children: [
            .text(
              '#strip [role=tablist]{display:flex;width:300px;overflow-x:auto;white-space:nowrap} #strip [role=tab]{flex:none;width:80px;padding:0;border:0;margin:0}',
            ),
          ],
        ),
        div(id: 'strip', [
          SdkTabs(
            id: 'strip',
            label: 'Pages',
            controller: tabs,
            tabLabel: (value) => value,
            panel: (value) => .text(value),
          ),
        ]),
      ]),
    );
    await pumpEventQueue();
    final list =
        web.document.querySelector('#strip [role=tablist]')! as web.HTMLElement;
    final scrollY = web.window.scrollY;
    expect(list.scrollLeft, 0);
    tabs.select('tab3');
    await pumpEventQueue();
    // 3 * 80 + 80 = 320, 20 past the 300 viewport.
    expect(list.scrollLeft, closeTo(20, 1));
    tabs.select('tab1');
    await pumpEventQueue();
    // Already in view: stays.
    expect(list.scrollLeft, closeTo(20, 1));
    tabs.select('tab0');
    await pumpEventQueue();
    expect(list.scrollLeft, 0);
    expect(web.window.scrollY, scrollY);
  });
}
