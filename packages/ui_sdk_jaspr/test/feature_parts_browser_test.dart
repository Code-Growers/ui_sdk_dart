@TestOn('browser')
library;

// Hand-made combobox, select and menu composed from the generic primitives
// with the parts upstream ships as features: select-all, create, chips,
// checkbox and radio items, item indicators and a context trigger.
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

web.HTMLElement _byId(String id) =>
    web.document.getElementById(id)! as web.HTMLElement;

void _key(web.Element target, String key) => target.dispatchEvent(
  web.KeyboardEvent(
    'keydown',
    web.KeyboardEventInit(key: key, bubbles: true, cancelable: true),
  ),
);

Component _selectAllRow(ListSelectAllState view) => div(
  id: view.id,
  attributes: {
    'data-slot': 'select-all',
    'role': 'option',
    'aria-selected': '${view.checked}',
    'aria-checked': view.checked
        ? 'true'
        : view.indeterminate
        ? 'mixed'
        : 'false',
    if (view.disabled) 'aria-disabled': 'true',
    if (view.active) 'data-highlighted': '',
  },
  events: {
    'pointermove': (_) => view.highlight(),
    'click': (_) => view.press(),
  },
  [.text(view.label)],
);

class _Combobox extends StatelessComponent {
  const _Combobox(this.created, this.widths);
  final List<String> created;

  /// Each chip's width while it showed: a collapsed chip measures nothing.
  final Map<String, double> widths;

  @override
  Component build(BuildContext context) => SdkPrimitive(
    definition: comboboxPrimitive,
    options: SdkComboboxOptions.declarative(
      id: 'who',
      label: 'People',
      items: const [
        SelectOption('ada', 'Ada'),
        SelectOption('alan', 'Alan'),
        SelectOption('grace', 'Grace'),
      ],
      multiple: true,
      defaultValue: const ['ada', 'alan', 'grace'],
      defaultOpen: true,
      selectAllLabel: 'Everyone',
      onCreate: created.add,
    ),
    builder: (instance) {
      final parts = instance.parts;
      final editor = parts.input.resolve(null);
      final chips = parts.chips.resolve(null);
      final overflow = parts.chipsOverflow.resolve(null);
      final create = parts.create.resolve(null);
      final selected = instance.context.state;
      return div([
        SdkPrimitivePart(
          slot: 'label',
          builder: (_) {
            final label = parts.label.resolve(null);
            return span(id: label.id, [.text('People')]);
          },
        ),
        SdkDomPart(
          slot: 'chips',
          tag: 'div',
          id: chips.id,
          attributes: {
            'role': 'toolbar',
            'aria-orientation': 'horizontal',
            'aria-labelledby': ?chips.labelledBy,
            'style': 'display:flex;width:200px;white-space:nowrap',
          },
          children: [
            for (final value in selected)
              Builder(
                key: ValueKey(value),
                builder: (_) {
                  final chip = parts.chip.resolve(value);
                  final remove = parts.chipRemove.resolve(value);
                  return div(
                    id: chip.id,
                    attributes: {
                      'data-slot': 'chip',
                      'role': 'group',
                      'aria-label': chip.label,
                      'tabindex': '-1',
                      'data-value': chip.value,
                      if (chip.hidden) 'hidden': '',
                      'style': 'flex:none;width:60px;overflow:hidden;box-sizing:border-box',
                    },
                    events: {
                      'keydown': (event) {
                        final key = event as web.KeyboardEvent;
                        final handled = chip.key(
                          key.key,
                          rtl: false,
                          focus: (next) =>
                              (next == null
                                      ? _byId(editor.id)
                                      : _byId(parts.chip.resolve(next).id))
                                  .focus(),
                        );
                        if (handled) key.preventDefault();
                      },
                    },
                    [
                      span([.text(chip.label)]),
                      button(
                        attributes: {
                          'data-slot': 'chip-remove',
                          'type': 'button',
                          'tabindex': '-1',
                          'aria-label': 'Remove ${chip.label}',
                          if (remove.disabled) 'disabled': '',
                        },
                        events: {'click': (_) => remove.press()},
                        [.text('x')],
                      ),
                    ],
                  );
                },
              ),
            SdkDomPart(
              slot: 'chips-overflow',
              tag: 'span',
              attributes: {
                if (overflow.hidden) 'hidden': '',
                'style': 'flex:none;width:40px',
              },
              bind: (el) {
                final toolbar = el.parentElement!;
                for (var i = 0; i < toolbar.children.length; i++) {
                  final chip = toolbar.children.item(i)!;
                  if (chip.getAttribute('data-slot') == 'chip' &&
                      !chip.hasAttribute('hidden')) {
                    widths[chip.getAttribute('data-value')!] = chip
                        .getBoundingClientRect()
                        .width;
                  }
                }
                final measured = [for (final v in selected) widths[v]];
                final fits = comboboxChipsThatFit(
                  available: toolbar.getBoundingClientRect().width,
                  widths: measured,
                  overflow: 40,
                  reserve: 40,
                );
                overflow.fit(fits < measured.length ? fits : null);
                return null;
              },
              children: [.text('+${overflow.count} more')],
            ),
          ],
        ),
        input(
          id: editor.id,
          value: editor.text,
          attributes: {'role': 'combobox', 'aria-controls': editor.listId},
          events: {
            'input': (event) =>
                editor.edit((event.target! as web.HTMLInputElement).value),
          },
        ),
        div(
          id: editor.listId,
          attributes: {'role': 'listbox'},
          [
            for (final row in parts.viewport.resolve(null).rows)
              if (row is SelectAllOption)
                _selectAllRow(parts.selectAll.resolve(row.value))
              else if (row is! ComboboxCreateOption)
                div(attributes: {'role': 'option'}, [.text(row.label)]),
            if (create.present)
              div(
                id: create.id,
                attributes: {
                  'data-slot': 'create',
                  'role': 'option',
                  'aria-selected': 'false',
                  if (create.pending) 'aria-disabled': 'true',
                },
                events: {'click': (_) => create.press()},
                [.text(create.label)],
              ),
          ],
        ),
      ]);
    },
  );
}

class _Select extends StatelessComponent {
  const _Select();

  @override
  Component build(BuildContext context) => SdkPrimitive(
    definition: selectPrimitive,
    options: SdkSelectOptions.declarative(
      id: 'fruit',
      items: const [
        SelectOption('apple', 'Apple', group: 'Red'),
        SelectOption('cherry', 'Cherry', group: 'Red'),
        SelectOption('banana', 'Banana', group: 'Yellow'),
      ],
      multiple: true,
      defaultOpen: true,
      selectAllLabel: 'All fruit',
      groupSelectAllLabel: (group) => 'All $group',
    ),
    builder: (instance) {
      final parts = instance.parts;
      return div(
        attributes: {'role': 'listbox'},
        [
          for (final row in parts.viewport.resolve(null).rows)
            if (row is SelectAllOption)
              _selectAllRow(parts.selectAll.resolve(row.value))
            else
              Builder(
                builder: (_) {
                  final item = parts.item.resolve(row.value);
                  return div(
                    id: item.id,
                    attributes: {
                      'role': 'option',
                      'aria-selected': '${item.selected}',
                    },
                    [.text(item.label)],
                  );
                },
              ),
        ],
      );
    },
  );
}

class _Menu extends StatelessComponent {
  const _Menu(this.payloads);
  final List<Object?> payloads;

  @override
  Component build(BuildContext context) => SdkPrimitive(
    definition: menuPrimitive,
    options: SdkMenuOptions.declarative(
      id: 'view',
      label: 'View',
      items: const [
        MenuEntry('wrap', 'Wrap lines', kind: MenuEntryKind.checkbox),
        MenuRadioGroup(
          'size',
          'Size',
          initialValue: 'm',
          children: [
            MenuEntry(
              'small',
              'Small',
              kind: MenuEntryKind.radio,
              radioValue: 's',
            ),
            MenuEntry(
              'medium',
              'Medium',
              kind: MenuEntryKind.radio,
              radioValue: 'm',
            ),
          ],
        ),
      ],
      onPayloadChange: (change) => payloads.add(change.value),
    ),
    builder: (instance) {
      final parts = instance.parts;
      const area = MenuTriggerProps('area', payload: 'row 7');
      final context = parts.contextTrigger.resolve(area);
      final content = parts.content.resolve(null);
      final anchor = instance.api.controller.anchor;

      Component indicator(String id) {
        final view = parts.itemIndicator.resolve(id);
        if (!view.checked) return Component.fragment(const []);
        return span(
          attributes: {'data-slot': 'item-indicator', 'aria-hidden': 'true'},
          [.text('*')],
        );
      }

      Component checkable({
        required String id,
        required String role,
        required String label,
        required bool checked,
        required bool active,
        required void Function() highlight,
        required void Function() press,
        required String entry,
      }) => div(
        id: id,
        attributes: {
          'role': role,
          'tabindex': '-1',
          'aria-checked': '$checked',
          if (active) 'data-highlighted': '',
        },
        events: {'pointermove': (_) => highlight(), 'click': (_) => press()},
        [indicator(entry), .text(label)],
      );

      final wrap = parts.checkboxItem.resolve('wrap');
      final group = parts.radioGroup.resolve('size');
      return div([
        div(
          id: 'area',
          attributes: {
            'data-slot': 'context-trigger',
            'data-state': context.open ? 'open' : 'closed',
            'style': 'width:300px;height:200px',
          },
          events: {
            'contextmenu': (event) {
              if (context.disabled) return;
              event.preventDefault();
              final mouse = event as web.MouseEvent;
              context.openAt(
                point: (
                  x: mouse.clientX.toDouble(),
                  y: mouse.clientY.toDouble(),
                ),
              );
            },
          },
          [.text('Right-click here')],
        ),
        if (content.open)
          div(
            id: 'view-menu',
            attributes: {
              'role': 'menu',
              'aria-label': content.label,
              'style':
                  'position:fixed;left:${anchor?.x ?? 0}px;top:${anchor?.y ?? 0}px',
            },
            [
              checkable(
                id: wrap.id,
                role: 'menuitemcheckbox',
                label: wrap.label,
                checked: wrap.checked,
                active: wrap.active,
                highlight: wrap.highlight,
                press: wrap.press,
                entry: 'wrap',
              ),
              div(
                id: group.id,
                attributes: {'role': 'group', 'data-value': ?group.value},
                [
                  for (final id in const ['small', 'medium'])
                    Builder(
                      builder: (_) {
                        final radio = parts.radioItem.resolve(id);
                        return checkable(
                          id: radio.id,
                          role: 'menuitemradio',
                          label: radio.label,
                          checked: radio.checked,
                          active: radio.active,
                          highlight: radio.highlight,
                          press: radio.press,
                          entry: id,
                        );
                      },
                    ),
                ],
              ),
            ],
          ),
      ]);
    },
  );
}

void main() {
  testClient('an authored combobox selects all, removes chips and creates', (
    tester,
  ) async {
    final created = <String>[];
    tester.pumpComponent(_Combobox(created, {}));
    await pumpEventQueue();
    await pumpEventQueue();

    final toolbar = _byId('who-chips');
    expect(toolbar.getAttribute('aria-labelledby'), 'who-label');
    // Three 60px chips in 200px, beside a 40px overflow and 40px for the
    // input: the last one collapses.
    expect(_byId('who-chip-grace').hasAttribute('hidden'), isTrue);
    expect(_byId('who-chip-alan').hasAttribute('hidden'), isFalse);
    final overflow =
        toolbar.querySelector('[data-slot=chips-overflow]')! as web.HTMLElement;
    expect(overflow.hasAttribute('hidden'), isFalse);
    expect(overflow.textContent, '+1 more');

    var all = web.document.querySelector('[data-slot=select-all]')!;
    expect(all.getAttribute('aria-checked'), 'true');
    (all as web.HTMLElement).click();
    await pumpEventQueue();
    expect(web.document.querySelectorAll('[data-slot=chip]').length, 0);
    all = web.document.querySelector('[data-slot=select-all]')!;
    expect(all.getAttribute('aria-checked'), 'false');
    (all as web.HTMLElement).click();
    await pumpEventQueue();
    expect(web.document.querySelectorAll('[data-slot=chip]').length, 3);

    (_byId('who-chip-alan').querySelector('[data-slot=chip-remove]')!
            as web.HTMLElement)
        .click();
    await pumpEventQueue();
    expect(web.document.getElementById('who-chip-alan'), isNull);

    final ada = _byId('who-chip-ada')..focus();
    _key(ada, 'Delete');
    await pumpEventQueue();
    expect(web.document.getElementById('who-chip-ada'), isNull);
    expect(web.document.activeElement?.id, 'who-chip-grace');
    _key(web.document.activeElement!, 'Escape');
    expect(web.document.activeElement?.id, 'who-input');

    final input = _byId('who-input') as web.HTMLInputElement
      ..value = 'Kim'
      ..dispatchEvent(
        web.InputEvent('input', web.InputEventInit(bubbles: true)),
      );
    await pumpEventQueue();
    final create = web.document.querySelector('[data-slot=create]')!;
    expect(create.textContent, 'Create “Kim”');
    (create as web.HTMLElement).click();
    await pumpEventQueue();
    expect(created, ['Kim']);
    expect(input.value, '');
    expect(web.document.querySelector('[data-slot=create]'), isNull);
  });

  testClient('an authored select toggles the whole list and each group', (
    tester,
  ) async {
    tester.pumpComponent(const _Select());
    await pumpEventQueue();
    web.HTMLElement row(String label) {
      final rows = web.document.querySelectorAll('[data-slot=select-all]');
      for (var i = 0; i < rows.length; i++) {
        final el = rows.item(i)! as web.HTMLElement;
        if (el.textContent == label) return el;
      }
      throw StateError('No select-all row $label');
    }

    String selected() {
      final rows = web.document.querySelectorAll(
        '[aria-selected=true][role=option]:not([data-slot])',
      );
      return [for (var i = 0; i < rows.length; i++) rows.item(i)!.textContent]
          .join(',');
    }

    row('All Red').click();
    await pumpEventQueue();
    expect(row('All Red').getAttribute('aria-checked'), 'true');
    expect(row('All fruit').getAttribute('aria-checked'), 'mixed');
    expect(row('All Yellow').getAttribute('aria-checked'), 'false');
    expect(selected(), 'Apple,Cherry');
    row('All fruit').click();
    await pumpEventQueue();
    expect(row('All fruit').getAttribute('aria-checked'), 'true');
    expect(selected(), 'Apple,Cherry,Banana');
    row('All fruit').click();
    await pumpEventQueue();
    expect(row('All fruit').getAttribute('aria-checked'), 'false');
    expect(selected(), '');
  });

  testClient('an authored context menu opens at the pointer and checks items', (
    tester,
  ) async {
    final payloads = <Object?>[];
    tester.pumpComponent(_Menu(payloads));
    await pumpEventQueue();
    final area = _byId('area');
    expect(area.getAttribute('data-state'), 'closed');
    final rect = area.getBoundingClientRect();
    area.dispatchEvent(
      web.MouseEvent(
        'contextmenu',
        web.MouseEventInit(
          bubbles: true,
          cancelable: true,
          button: 2,
          clientX: (rect.left + 50).round(),
          clientY: (rect.top + 20).round(),
        ),
      ),
    );
    await pumpEventQueue();
    expect(area.getAttribute('data-state'), 'open');
    expect(payloads, ['row 7']);
    final menu = _byId('view-menu').getBoundingClientRect();
    expect(menu.left, closeTo(rect.left + 50, 1));
    expect(menu.top, closeTo(rect.top + 20, 1));

    final wrap = _byId('view-item-wrap');
    expect(wrap.getAttribute('aria-checked'), 'false');
    expect(wrap.querySelector('[data-slot=item-indicator]'), isNull);
    wrap.click();
    await pumpEventQueue();
    expect(_byId('view-item-wrap').getAttribute('aria-checked'), 'true');
    expect(
      _byId('view-item-wrap').querySelector('[data-slot=item-indicator]'),
      isNotNull,
    );

    expect(_byId('view-group-size').getAttribute('data-value'), 'm');
    expect(
      _byId('view-item-medium').querySelector('[data-slot=item-indicator]'),
      isNotNull,
    );
    _byId('view-item-small').click();
    await pumpEventQueue();
    expect(_byId('view-group-size').getAttribute('data-value'), 's');
    expect(_byId('view-item-small').getAttribute('aria-checked'), 'true');
    expect(_byId('view-item-medium').getAttribute('aria-checked'), 'false');
    expect(
      _byId('view-item-medium').querySelector('[data-slot=item-indicator]'),
      isNull,
    );
  });
}
