@TestOn('browser')
library;

import 'dart:async';

// Jaspr's HTML elements are lowercase classes (label, form, option, a, b,
// i, p, s...), so short parameter names here shadow them on purpose.
// ignore_for_file: avoid_types_as_parameter_names

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

import 'remount.dart';

/// What an agent's step can't do though the app's own code can, and what a
/// step, an undo or a stage does when the page changes under it.
void main() {
  late ObservationRegistry registry;
  setUp(() => registry = ObservationRegistry());

  Future<void> show(ClientTester tester, Component child) async {
    tester.remount(SdkObservationScope(registry: registry, child: child));
    await pumpEventQueue();
  }

  Future<AgentResult> act(String ref, String action, Object? value) =>
      registry.act([
        AgentStep(ref, action, [value]),
      ]);

  web.HTMLElement el(String id) =>
      web.document.getElementById(id)! as web.HTMLElement;

  testClient('an agent closes a dialog only when a person can', (tester) async {
    final c = SdkDialogController(dismissible: false);
    Future<void> build({bool modal = true}) => show(
      tester,
      SdkDialog(
        id: 'terms',
        title: 'Terms',
        trigger: 'Read',
        modal: modal,
        controller: c,
        content: (_) => .text('Text'),
      ),
    );
    await build();
    c.open();
    await pumpEventQueue();
    var result = await act('Terms', 'setOpen', false);
    expect(result.status, AgentStatus.refused);
    expect(result.message, contains("a person can't dismiss it"));
    expect(c.isOpen, isTrue);
    expect(c.close(), isTrue);
    await pumpEventQueue();

    // Its trigger stays in reach, and closes it.
    await build(modal: false);
    c.open();
    await pumpEventQueue();
    result = await act('Terms', 'setOpen', false);
    expect((result.ok, c.isOpen), (true, false), reason: result.message);

    final busy = SdkDialogController(initialOpen: true);
    await show(
      tester,
      SdkDialog(
        id: 'save',
        title: 'Save',
        controller: busy,
        content: (_) => .text('Text'),
      ),
    );
    final saving = Completer<void>();
    unawaited(busy.pressClose(action: () => saving.future));
    result = await act('Save', 'setOpen', false);
    expect(result.message, contains('its action is running'));
    expect(busy.isOpen, isTrue);
    saving.complete();
    await pumpEventQueue();
    expect(busy.isOpen, isFalse);
  });

  testClient('an agent closes a popover only when a person can', (
    tester,
  ) async {
    final c = SdkPopoverController(dismissible: false);
    for (final modal in [true, false]) {
      await show(
        tester,
        SdkPopover(
          id: 'tips',
          controller: c,
          label: 'Tips',
          trigger: 'Open',
          modal: modal,
          content: (_) => .text('Text'),
        ),
      );
      c.open();
      await pumpEventQueue();
      final result = await act('Tips', 'setOpen', false);
      expect((result.ok, c.isOpen), (!modal, modal), reason: result.message);
      c.close();
      await pumpEventQueue();
    }
  });

  testClient('a closed list with a mark that is known opens only once a '
      'person agreed', (tester) async {
    final opened = <bool>[];
    final c = SelectController(const [
      SelectOption('keep', 'Keep'),
      SelectOption('drop', 'Drop', confirm: 'Sure?'),
    ], onOpenChange: (change) => opened.add(change.value));
    await show(
      tester,
      SdkPrimitive(
        definition: selectPrimitive,
        options: SdkSelectOptions(id: 'plan', label: 'Plan', controller: c),
        observationLabel: 'Plan',
        builder: (it) => div([
          if (it.api.controller.isOpen)
            for (final option in c.options)
              div(id: it.api.optionId(option.value), [.text(option.label)]),
        ]),
      ),
    );
    expect(
      (await act('Plan', 'setValue', ['drop'])).status,
      AgentStatus.confirmationRequired,
    );
    expect(opened, isEmpty);
    final asked = <String?>[];
    Future<AgentResult> answer(bool yes) => registry.act(
      [
        AgentStep('Plan', 'setValue', [
          ['drop'],
        ]),
      ],
      allow: (control, _) {
        asked.add(control.confirm);
        expect(opened, isEmpty);
        return yes;
      },
    );
    expect((await answer(false)).ok, isFalse);
    expect(opened, isEmpty);
    expect(c.selected, isNull);
    expect((await answer(true)).ok, isTrue);
    expect(c.selected, 'drop');
    expect(asked, ['Sure?', 'Sure?']);
    expect(opened, [true, false]);

    // An undo that asks does the same.
    opened.clear();
    final history = SdkHistory(
      registry,
      allow: (_, _) {
        expect(opened, isEmpty);
        return false;
      },
    );
    addTearDown(history.dispose);
    c.setValues([]);
    c.setValues(['drop']);
    c.setValues([]);
    opened.clear();
    await history.seekAsync(history.entries.length - 1);
    expect(opened, isEmpty);
  });

  testClient('a menu that changes as it opens runs no other entry', (
    tester,
  ) async {
    var ran = 0;
    MenuEntry entry(String label, {bool disabled = false, String? confirm}) =>
        MenuEntry(
          'send',
          label,
          disabled: disabled,
          confirm: confirm,
          onSelect: (_) => ran++,
        );
    for (final next in [
      const MenuEntry('other', 'Other'),
      entry('Send', disabled: true),
      entry('Send', confirm: 'Sure?'),
      entry('Send to all'),
    ]) {
      registry = ObservationRegistry();
      var open = false;
      await show(
        tester,
        StatefulBuilder(
          builder: (_, setState) => SdkPrimitive(
            definition: menuPrimitive,
            options: SdkMenuOptions.declarative(
              id: 'menu',
              items: [open ? next : entry('Send')],
              onOpenChange: (change) => setState(() => open = change.value),
            ),
            observationLabel: 'Actions',
            builder: (it) => div([
              if (it.api.controller.open)
                for (final entry in it.api.controller.entries)
                  div(id: it.api.itemId(entry.id), [.text(entry.label)]),
            ]),
          ),
        ),
      );
      final result = await registry.act([
        AgentStep('Actions', 'select', ['send']),
      ]);
      expect(result.ok, isFalse, reason: next.label);
      expect((open, ran), (false, 0), reason: next.label);

      registry = ObservationRegistry();
      final c = SdkMenuController([entry('Send')]);
      c.addListener(() {
        if (c.open && c.entries.single != next) c.replaceEntries([next]);
      });
      await show(tester, SdkMenu(id: 'row', label: 'Row', controller: c));
      final pressed = await act('Row', 'press', 'send');
      expect(pressed.status, AgentStatus.refused, reason: next.label);
      expect((c.open, ran), (false, 0), reason: next.label);
    }
  });

  testClient('a closed menu stays closed for an entry it cannot run', (
    tester,
  ) async {
    final opened = <bool>[], running = Completer<void>();
    SdkMenuController menu() => SdkMenuController([
      MenuEntry('send', 'Send', onSelect: (_) => running.future),
    ], onOpenChange: (change) => opened.add(change.value));
    final c = menu(), headless = menu();
    await show(
      tester,
      div([
        SdkMenu(id: 'row', label: 'Row', controller: c),
        SdkPrimitive(
          definition: menuPrimitive,
          options: SdkMenuOptions(id: 'menu', controller: headless),
          observationLabel: 'Actions',
          builder: (it) => div([
            // It stays on the page, so its marks are read without opening it.
            for (final entry in it.api.controller.entries)
              div(id: it.api.itemId(entry.id), [.text(entry.label)]),
          ]),
        ),
      ]),
    );
    for (final (menu, ref, action) in [
      (c, 'Row', 'press'),
      (headless, 'Actions', 'select'),
    ]) {
      menu.setOpen(true);
      unawaited(menu.choose('send'));
      menu.setOpen(false);
      await pumpEventQueue();
      opened.clear();
      for (final entry in ['Nope', 'send']) {
        final result = await act(ref, action, entry);
        expect(result.status, AgentStatus.refused, reason: '$ref $entry');
        expect((menu.open, opened.length), (false, 0), reason: '$ref $entry');
      }
    }
    running.complete();
    await pumpEventQueue();
  });

  testClient('a context menu the app opens keeps its place while an agent '
      'reads the page', (tester) async {
    final c = SdkMenuController(const [
      MenuEntry('copy', 'Copy'),
    ], controlledOpen: false);
    await show(
      tester,
      SdkMenu(
        id: 'actions',
        label: 'Actions',
        controller: c,
        contextTrigger: true,
      ),
    );
    el('actions-trigger').dispatchEvent(
      web.MouseEvent(
        'contextmenu',
        web.MouseEventInit(clientX: 120, clientY: 160, cancelable: true),
      ),
    );
    await pumpEventQueue();
    registry.snapshot();
    c.syncOpen(true);
    await pumpEventQueue();
    var at = el('actions-popup').getBoundingClientRect();
    expect((at.x, at.y), (120, 160));

    // An agent opens it at its trigger.
    c.syncOpen(false);
    await pumpEventQueue();
    final opening = act('Actions', 'setOpen', true);
    await pumpEventQueue();
    c.syncOpen(true);
    expect((await opening).ok, isTrue);
    at = el('actions-popup').getBoundingClientRect();
    expect((at.x, at.y), isNot((120, 160)));
  });

  testClient('an undo finds the record it was made on', (tester) async {
    final history = SdkHistory(registry);
    addTearDown(history.dispose);
    late void Function(void Function()) update;
    Object? shown = 'ada';
    var label = 'Alerts';
    final on = <Object?, bool>{};
    await show(
      tester,
      StatefulBuilder(
        builder: (_, setState) {
          update = setState;
          final id = shown;
          return id == null
              ? div([])
              : SdkObservationRecord(
                  id: id,
                  child: SdkSwitch(
                    key: ValueKey(id),
                    defaultChecked: on[id] ?? false,
                    onChanged: (next) => on[id] = next,
                    child: .text(label),
                  ),
                );
        },
      ),
    );
    Future<void> turn(Object? id) async {
      update(() => shown = id);
      await pumpEventQueue();
      registry.snapshot();
    }

    expect((await act('Alerts', 'setChecked', true)).ok, isTrue);
    on['grace'] = true;
    await turn('grace');
    expect(history.undoSource(ChangeSource.agent), hasLength(1));
    expect(on, {'ada': true, 'grace': true});
    await turn(null);
    await turn('ada');
    expect(history.undoSource(ChangeSource.agent), isEmpty);
    expect(on, {'ada': false, 'grace': true});

    // Another label is still the same control.
    expect((await act('Alerts', 'setChecked', true)).ok, isTrue);
    update(() => label = 'Warnings');
    await pumpEventQueue();
    expect(history.undoSource(ChangeSource.agent), isEmpty);
    expect(on['ada'], isFalse);
  });

  testClient('an undo finds the record of a native control', (tester) async {
    final history = SdkHistory(registry);
    addTearDown(history.dispose);
    late void Function(void Function()) update;
    var shown = 'ada', value = '';
    await show(
      tester,
      SdkDomObservation(
        id: 'page',
        child: StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return div(
              key: ValueKey(shown),
              attributes: {'data-agent-record': shown},
              [
                input(
                  id: 'note',
                  value: value,
                  attributes: const {
                    'aria-label': 'Note',
                    'data-agent-native': '',
                  },
                ),
              ],
            );
          },
        ),
      ),
    );
    String note() => (el('note') as web.HTMLInputElement).value;
    expect((await act('Note', 'setValue', 'Hi')).ok, isTrue);
    value = 'Hi';
    update(() => shown = 'grace');
    await pumpEventQueue();
    registry.snapshot();
    expect(history.undoSource(ChangeSource.agent), hasLength(1));
    expect(note(), 'Hi');
    update(() => shown = 'ada');
    await pumpEventQueue();
    registry.snapshot();
    expect(history.undoSource(ChangeSource.agent), isEmpty);
    expect(note(), '');
  });

  testClient('a stage restores a slider that moved to its step', (
    tester,
  ) async {
    final c = SliderController(initial: [20], step: 10);
    await show(
      tester,
      SdkSlider(id: 'volume', controller: c, thumbLabel: (_) => 'Volume'),
    );
    final control = registry.snapshot().single;
    final stage = await stageChanges(registry, [
      StagedChange(control.ref, [37], key: control.state.keys.first),
    ]);
    expect(c.values, [40]);
    expect(await stage.revert(), isEmpty);
    expect(c.values, [20]);
  });

  testClient('an agent names no endless range in a calendar', (tester) async {
    final c = CalendarController(
      mode: CalendarMode.range,
      initialMonth: DateTime(2026),
    );
    await show(tester, SdkCalendar(id: 'stay', controller: c, label: 'Stay'));
    final result = await act('Stay', 'setValue', ['2026-01-01', '9000-01-01']);
    expect(result.status, AgentStatus.refused);
    expect(result.message, contains('up to 3660 days'));
    expect(c.value, isEmpty);
    expect(c.setValue([DateTime(2026), DateTime(2060)]), isTrue);
  });

  testClient('a call that is cancelled as a menu opens runs no entry', (
    tester,
  ) async {
    var ran = 0;
    final cancel = Completer<void>();
    final c = SdkMenuController(
      [MenuEntry('send', 'Send', onSelect: (_) => ran++)],
      onOpenChange: (change) {
        if (change.value) cancel.complete();
      },
    );
    await show(tester, SdkMenu(id: 'share', label: 'Share', controller: c));
    final result = await registry.act([
      AgentStep('Share', 'press', ['Send']),
    ], cancel: cancel.future);
    expect(result.status, AgentStatus.cancelled);
    expect((c.open, ran), (false, 0));
  });
}
