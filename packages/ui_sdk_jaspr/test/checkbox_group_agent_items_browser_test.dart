@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

/// A grouped checkbox named by its text.
Component _box(
  CheckboxGroupApi group,
  String value,
  String label, {
  bool parent = false,
  bool disabled = false,
}) => SdkPrimitive(
  definition: checkboxPrimitive,
  options: SdkCheckboxOptions.declarative(
    group: group,
    value: value,
    parent: parent,
    disabled: disabled,
  ),
  builder: (instance) {
    final root = instance.parts.root.resolve(null);
    return SdkDomPart(
      slot: 'root',
      tag: 'button',
      id: value.isEmpty ? 'all' : value,
      attributes: {
        'type': 'button',
        'role': 'checkbox',
        'aria-checked': root.mixed ? 'mixed' : '${root.on}',
        if (root.disabled) 'disabled': '',
      },
      events: {'click': (event) => root.press(event)},
      children: [Component.text(label)],
    );
  },
);

// Upstream's checkbox group lists its checkboxes for agents (agent `items`).
void main() {
  testClient('a checkbox group lists its checkboxes in page order', (
    tester,
  ) async {
    final registry = ObservationRegistry();
    final changes = <List<String>>[];
    tester.pumpComponent(
      SdkPrimitive(
        definition: checkboxGroupPrimitive,
        options: SdkCheckboxGroupOptions.declarative(
          onValueChange: (change) => changes.add(change.value),
        ),
        observer: registry,
        observationLabel: 'Fruit',
        builder: (instance) => SdkDomPart(
          slot: 'group',
          tag: 'div',
          id: 'group',
          attributes: const {'role': 'group'},
          children: [
            _box(instance.api, '', 'All fruit', parent: true),
            _box(instance.api, 'apple', 'Apple'),
            _box(instance.api, 'pear', 'Pear'),
            _box(instance.api, 'plum', 'Plum', disabled: true),
          ],
        ),
      ),
    );
    await pumpEventQueue();
    List<AgentItem> items() => registry.query(within: 'Fruit').single.items;
    expect(items().map((item) => item.label), ['Apple', 'Pear', 'Plum']);
    expect(items().map((item) => item.disabled), [false, false, true]);
    final group = web.document.getElementById('group')!;
    group.insertBefore(web.document.getElementById('pear')!, group.firstChild);
    expect(items().map((item) => item.value), ['pear', 'apple', 'plum']);
    expect(
      (await registry.act([
        AgentStep('Fruit', 'setValue', [
          ['apple'],
        ]),
      ])).status,
      AgentStatus.completed,
    );
    expect(changes.last, ['apple']);
  });

  testClient('a hidden checkbox is left out of the items', (tester) async {
    final registry = ObservationRegistry();
    tester.pumpComponent(
      SdkPrimitive(
        definition: checkboxGroupPrimitive,
        options: const SdkCheckboxGroupOptions.declarative(),
        observer: registry,
        observationLabel: 'Fruit',
        builder: (instance) => SdkDomPart(
          slot: 'group',
          tag: 'div',
          attributes: const {'role': 'group'},
          children: [
            _box(instance.api, 'apple', 'Apple'),
            div(
              attributes: const {'hidden': ''},
              [_box(instance.api, 'pear', 'Pear')],
            ),
          ],
        ),
      ),
    );
    await pumpEventQueue();
    expect(
      registry.query(within: 'Fruit').single.items.map((item) => item.value),
      ['apple'],
    );
  });

  testClient('an agent leaves checkboxes the page disables or marks alone', (
    tester,
  ) async {
    final registry = ObservationRegistry();
    late CheckboxGroupApi group;
    tester.pumpComponent(
      SdkPrimitive(
        definition: checkboxGroupPrimitive,
        options: const SdkCheckboxGroupOptions.declarative(),
        observer: registry,
        observationLabel: 'Fruit',
        builder: (instance) {
          group = instance.api;
          return SdkDomPart(
            slot: 'group',
            tag: 'div',
            attributes: const {'role': 'group'},
            children: [
              _box(instance.api, 'apple', 'Apple'),
              fieldset(
                attributes: const {'disabled': ''},
                [_box(instance.api, 'pear', 'Pear')],
              ),
              div(
                attributes: const {'data-agent-hidden': ''},
                [_box(instance.api, 'plum', 'Plum')],
              ),
            ],
          );
        },
      ),
    );
    await pumpEventQueue();
    await registry.act([
      AgentStep('Fruit', 'setAll', [true]),
    ]);
    expect(group.value, ['apple']);
    // The mark is for agents only.
    group.setAll(true);
    expect(group.value, ['apple', 'plum']);
  });
}
