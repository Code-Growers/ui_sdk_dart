@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

// An agent reads a component's items in the order the page shows them
// (upstream 9945702, 0f7dffc).
void main() {
  List<String> rendered(String selector) {
    final nodes = web.document.querySelectorAll(selector);
    return [
      for (var i = 0; i < nodes.length; i++)
        (nodes.item(i)! as web.Element).textContent!.trim(),
    ];
  }

  testClient('composed toggle group items follow the rendered toggles', (
    tester,
  ) async {
    final registry = ObservationRegistry();
    final c = ToggleGroupController([], multiple: true);
    tester.pumpComponent(
      SdkPrimitive(
        definition: toggleGroupPrimitive,
        options: ToggleGroupOptions(controller: c),
        observer: registry,
        observationLabel: 'Format',
        builder: (_) => const SdkDomPart(
          slot: 'group',
          tag: 'div',
          id: 'format',
          children: [
            SdkToggle(id: 'bold', value: 'b', child: Component.text('Bold')),
            SdkToggle(
              id: 'italic',
              value: 'i',
              child: Component.text('Italic'),
            ),
            SdkToggle(
              id: 'underline',
              value: 'u',
              disabled: true,
              child: Component.text('Underline'),
            ),
          ],
        ),
      ),
    );
    await pumpEventQueue();
    List<AgentItem> items() => registry.query(within: 'Format').single.items;
    expect(items().map((item) => item.label), ['Bold', 'Italic', 'Underline']);
    expect(items().last.disabled, isTrue);
    final group = web.document.getElementById('format')!;
    group.insertBefore(
      web.document.getElementById('underline')!,
      group.firstChild,
    );
    expect(items().map((item) => item.value), ['u', 'b', 'i']);
    expect(items().first.disabled, isTrue);
    group.insertBefore(
      web.document.getElementById('italic')!,
      group.firstChild,
    );
    expect(items().map((item) => item.label), ['Italic', 'Underline', 'Bold']);
    expect(
      (await registry.act([
        AgentStep('Format', 'setValue', [
          ['b', 'i'],
        ]),
      ])).status,
      AgentStatus.completed,
    );
    expect(c.value, ['i', 'b']);
  });

  testClient('select items follow its rendered options and groups', (
    tester,
  ) async {
    final registry = ObservationRegistry();
    final c = SelectController(const [
      SelectOption('ber', 'Berlin', group: 'Europe'),
      SelectOption('par', 'Paris', group: 'Europe'),
      SelectOption('tok', 'Tokyo', group: 'Asia'),
      SelectOption('lis', 'Lisbon', group: 'Europe'),
    ]);
    tester.pumpComponent(
      SdkObservationScope(
        registry: registry,
        child: SdkSelect(
          id: 'city',
          label: 'City',
          placeholder: 'Choose',
          controller: c,
        ),
      ),
    );
    await pumpEventQueue();
    c.open();
    await pumpEventQueue();
    final shown = rendered('[role=option]');
    expect(shown, ['Berlin', 'Paris', 'Tokyo', 'Lisbon']);
    expect(
      registry.query(within: 'City').single.items.map((item) => item.label),
      shown,
    );
  });

  testClient('combobox items follow its rendered options', (tester) async {
    final registry = ObservationRegistry();
    final c = ComboboxController(const [
      SelectOption('mango', 'Mango'),
      SelectOption('apple', 'Apple'),
      SelectOption('kiwi', 'Kiwi'),
    ]);
    tester.pumpComponent(
      SdkObservationScope(
        registry: registry,
        child: SdkCombobox(id: 'fruit', label: 'Fruit', controller: c),
      ),
    );
    await pumpEventQueue();
    c.show();
    await pumpEventQueue();
    final shown = rendered('[role=option]');
    expect(shown, ['Mango', 'Apple', 'Kiwi']);
    expect(
      registry.query(within: 'Fruit').single.items.map((item) => item.label),
      shown,
    );
  });

  testClient('menu items follow its rendered entries', (tester) async {
    final registry = ObservationRegistry();
    final c = SdkMenuController(const [
      MenuEntry('rename', 'Rename'),
      MenuEntry('gap', '', kind: MenuEntryKind.separator),
      MenuEntry('archive', 'Archive'),
      MenuEntry('delete', 'Delete', disabled: true),
    ]);
    tester.pumpComponent(
      SdkObservationScope(
        registry: registry,
        child: SdkMenu(id: 'file', label: 'File actions', controller: c),
      ),
    );
    await pumpEventQueue();
    c.setOpen(true);
    await pumpEventQueue();
    final shown = rendered('[role=menuitem]');
    expect(shown, ['Rename', 'Archive', 'Delete']);
    final items = registry.query(within: 'File actions').single.items;
    expect(items.map((item) => item.label), shown);
    expect(items.last.disabled, isTrue);
  });

  testClient('command items follow its rendered results, grouped and ranked', (
    tester,
  ) async {
    final registry = ObservationRegistry();
    final c = CommandController(const [
      CommandItem('new', 'New file', group: 'File'),
      CommandItem('theme', 'Toggle theme'),
      CommandItem('save', 'Save file', group: 'File'),
      CommandItem('help', 'Open help', group: 'Help'),
      CommandItem('close', 'Close file', group: 'File'),
    ]);
    tester.pumpComponent(
      SdkObservationScope(
        registry: registry,
        child: SdkCommand(id: 'tools', label: 'Tools', controller: c),
      ),
    );
    await pumpEventQueue();
    List<String> agent() => [
      for (final item in registry.query(within: 'Tools').single.items)
        item.label,
    ];
    final shown = rendered('[role=option]');
    expect(shown, [
      'New file',
      'Save file',
      'Close file',
      'Toggle theme',
      'Open help',
    ]);
    expect(agent(), shown);
    c.search('help');
    await pumpEventQueue();
    expect(rendered('[role=option]'), ['Open help']);
    expect(agent(), ['Open help']);
    c.search('file');
    await pumpEventQueue();
    expect(agent(), rendered('[role=option]'));
  });

  // Dart has no elementOf; what places a component is the element it's read
  // from, so a trigger menu whose triggers carry the items is read from its
  // editor, not from a part of its closed popup (upstream 0f7dffc).
  testClient(
    'a trigger menu whose triggers carry the items is placed at its editor',
    (tester) async {
      final registry = ObservationRegistry();
      final c = TriggerMenuController(TokenInputController(), const [
        TriggerDefinition(
          '@',
          items: [
            SelectOption('hollis', 'Hollis Grant'),
            SelectOption('ines', 'Inès Moreau'),
          ],
        ),
      ]);
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: div([
            // The closed popup's parts render here, before everything else.
            div(id: 'popups', []),
            ul([
              li([
                .text('Draft'),
                SdkButton(builder: (_) => .text('Before'), action: () {}),
                SdkTriggerMenu(
                  id: 'message',
                  label: 'Message',
                  controller: c,
                  keepMounted: true,
                  container: '#popups',
                ),
                SdkButton(builder: (_) => .text('After'), action: () {}),
              ]),
            ]),
          ]),
        ),
      );
      await pumpEventQueue();
      final panel = web.document.querySelector(
        '#popups [data-slot=trigger-menu-content]',
      );
      expect(panel, isNotNull);
      expect(c.open, isFalse);
      // The menu comes before the editor it holds, both where the editor is.
      final listed = registry.snapshot();
      expect(
        [for (final entry in listed) '${entry.component} ${entry.label}'],
        [
          'button Before',
          'trigger-menu Message',
          'token-input Message',
          'button After',
        ],
      );
      expect(listed[1].row, startsWith('Draft'));
      expect(registry.query(within: 'Message').first.component, 'trigger-menu');
    },
  );
}
