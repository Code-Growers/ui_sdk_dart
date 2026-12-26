import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

/// What an agent's step can't do though the app's own code can, and what a
/// step, an undo or a stage does when the page changes under it.
void main() {
  late ObservationRegistry registry;
  setUp(() => registry = ObservationRegistry());

  Future<void> show(WidgetTester tester, Widget child) async {
    await tester.pumpWidget(
      SdkObservationScope(
        registry: registry,
        child: WidgetsApp(
          key: UniqueKey(),
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => Center(child: child),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<AgentResult> act(
    WidgetTester tester,
    String ref,
    String action,
    Object? value,
  ) async {
    final run = registry.act([
      AgentStep(ref, action, [value]),
    ]);
    var done = false;
    unawaited(run.whenComplete(() => done = true));
    for (var i = 0; i < 100 && !done; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    return run;
  }

  testWidgets('an agent closes a dialog only when a person can', (
    tester,
  ) async {
    final c = SdkDialogController(dismissible: false);
    Future<void> build({bool modal = true}) => show(
      tester,
      SdkDialog(
        title: 'Terms',
        trigger: 'Read',
        modal: modal,
        controller: c,
        content: (_) => const Text('Text'),
      ),
    );
    await build();
    c.open();
    await tester.pumpAndSettle();
    var result = await act(tester, 'Terms', 'setOpen', false);
    expect(result.status, AgentStatus.refused);
    expect(result.message, contains("a person can't dismiss it"));
    expect(c.isOpen, isTrue);
    expect(c.close(), isTrue);
    await tester.pumpAndSettle();

    // Its trigger stays in reach, and closes it.
    await build(modal: false);
    c.open();
    await tester.pumpAndSettle();
    result = await act(tester, 'Terms', 'setOpen', false);
    expect((result.ok, c.isOpen), (true, false), reason: result.message);

    final busy = SdkDialogController(initialOpen: true);
    await show(
      tester,
      SdkDialog(
        title: 'Save',
        controller: busy,
        content: (_) => const Text('Text'),
      ),
    );
    final saving = Completer<void>();
    unawaited(busy.pressClose(action: () => saving.future));
    result = await act(tester, 'Save', 'setOpen', false);
    expect(result.message, contains('its action is running'));
    expect(busy.isOpen, isTrue);
    saving.complete();
    await tester.pumpAndSettle();
    expect(busy.isOpen, isFalse);
  });

  testWidgets('an agent closes a popover only when a person can', (
    tester,
  ) async {
    final c = SdkPopoverController(dismissible: false);
    for (final modal in [true, false]) {
      await show(
        tester,
        SdkPopover(
          controller: c,
          label: 'Tips',
          trigger: 'Open',
          modal: modal,
          content: (_) => const Text('Text'),
        ),
      );
      c.open();
      await tester.pumpAndSettle();
      final result = await act(tester, 'Tips', 'setOpen', false);
      expect((result.ok, c.isOpen), (!modal, modal), reason: result.message);
      c.close();
      await tester.pumpAndSettle();
    }
  });

  testWidgets("the history names the agent when the app's state changes a "
      'frame later', (tester) async {
    final history = SdkHistory(registry);
    addTearDown(history.dispose);
    var on = false, amount = 'a';
    late StateSetter update;
    await show(
      tester,
      StatefulBuilder(
        builder: (_, setState) {
          update = setState;
          return Column(
            children: [
              SdkSwitch(
                checked: on,
                onChanged: (next) => setState(() => on = next),
                child: const Text('Alerts'),
              ),
              SdkPrimitive(
                definition: selectPrimitive,
                options: SdkSelectOptions.declarative(
                  id: 'plan',
                  items: const [SelectOption('a', 'A'), SelectOption('b', 'B')],
                  value: amount == 'a' ? const ['a'] : const ['b'],
                  onValueChange: (change) =>
                      setState(() => amount = change.value.single),
                ),
                observationLabel: 'Plan',
                builder: (_) => const Text('Plan'),
              ),
            ],
          );
        },
      ),
    );
    expect((await act(tester, 'Alerts', 'setChecked', true)).ok, isTrue);
    expect((await act(tester, 'Plan', 'setValue', ['b'])).ok, isTrue);
    expect((on, amount), (true, 'b'));
    ChangeSource sourceOf(String component) => history.entries
        .lastWhere((change) => change.component == component)
        .source;
    expect(sourceOf('switch'), ChangeSource.agent);
    expect(sourceOf('select'), ChangeSource.agent);
    // What the app sets on its own stays its own.
    update(() => on = false);
    await tester.pump();
    expect(sourceOf('switch'), ChangeSource.programmatic);
  });

  testWidgets('a menu that changes as it opens runs no other entry', (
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
            builder: (_) => const Text('Actions'),
          ),
        ),
      );
      final result = await act(tester, 'Actions', 'select', 'send');
      expect(result.status, AgentStatus.refused, reason: next.label);
      expect((open, ran), (false, 0), reason: next.label);

      final c = SdkMenuController([
        entry('Send'),
      ], onOpenChange: (change) => open = change.value);
      registry = ObservationRegistry();
      c.addListener(() {
        if (c.open && c.entries.single != next) c.replaceEntries([next]);
      });
      await show(tester, SdkMenu(label: 'Row', controller: c));
      final pressed = await act(tester, 'Row', 'press', 'send');
      expect(pressed.status, AgentStatus.refused, reason: next.label);
      expect((c.open, ran), (false, 0), reason: next.label);
    }
  });

  testWidgets('a closed menu stays closed for an entry it cannot run', (
    tester,
  ) async {
    final opened = <bool>[], running = Completer<void>();
    SdkMenuController menu() => SdkMenuController([
      MenuEntry('send', 'Send', onSelect: (_) => running.future),
    ], onOpenChange: (change) => opened.add(change.value));
    final c = menu(), headless = menu();
    await show(
      tester,
      Column(
        children: [
          SdkMenu(label: 'Row', controller: c),
          SdkPrimitive(
            definition: menuPrimitive,
            options: SdkMenuOptions(id: 'menu', controller: headless),
            observationLabel: 'Actions',
            builder: (_) => const Text('Actions'),
          ),
        ],
      ),
    );
    for (final (menu, ref, action) in [
      (c, 'Row', 'press'),
      (headless, 'Actions', 'select'),
    ]) {
      menu.setOpen(true);
      unawaited(menu.choose('send'));
      menu.setOpen(false);
      await tester.pumpAndSettle();
      opened.clear();
      for (final entry in ['Nope', 'send']) {
        final result = await act(tester, ref, action, entry);
        expect(result.status, AgentStatus.refused, reason: '$ref $entry');
        expect((menu.open, opened.length), (false, 0), reason: '$ref $entry');
      }
    }
    expect(find.text('Send'), findsNothing);
    running.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('a context menu the app opens keeps its place while an agent '
      'reads the page', (tester) async {
    late SdkMenuController c;
    c = SdkMenuController(const [
      MenuEntry('copy', 'Copy'),
    ], controlledOpen: false);
    await show(
      tester,
      SdkMenu(label: 'Actions', controller: c, contextTrigger: true),
    );
    final corner = tester.getTopLeft(find.text('Actions'));
    final point = corner + const Offset(3, 4);
    Future<void> rightClick() => tester.tapAt(
      point,
      buttons: kSecondaryMouseButton,
      kind: PointerDeviceKind.mouse,
    );
    await rightClick();
    registry.snapshot();
    c.syncOpen(true);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('Copy')), point);

    // An agent opens it at its trigger.
    c.syncOpen(false);
    await tester.pumpAndSettle();
    final opening = registry.act([
      AgentStep('Actions', 'setOpen', [true]),
    ]);
    await tester.pump();
    c.syncOpen(true);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
    expect((await opening).ok, isTrue);
    expect(tester.getTopLeft(find.text('Copy')), isNot(point));
  });

  testWidgets('an undo finds the record it was made on', (tester) async {
    final history = SdkHistory(registry);
    addTearDown(history.dispose);
    late StateSetter update;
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
              ? const SizedBox()
              : SdkObservationRecord(
                  id: id,
                  child: SdkSwitch(
                    defaultChecked: on[id] ?? false,
                    key: ValueKey(id),
                    onChanged: (next) => on[id] = next,
                    child: Text(label),
                  ),
                );
        },
      ),
    );
    Future<void> turn(Object? id) async {
      update(() => shown = id);
      await tester.pumpAndSettle();
      registry.snapshot();
    }

    expect((await act(tester, 'Alerts', 'setChecked', true)).ok, isTrue);
    on['grace'] = true;
    await turn('grace');
    expect(history.undoSource(ChangeSource.agent), hasLength(1));
    expect(on, {'ada': true, 'grace': true});
    await turn(null);
    await turn('ada');
    expect(history.undoSource(ChangeSource.agent), isEmpty);
    expect(on, {'ada': false, 'grace': true});

    // Another label is still the same control.
    expect((await act(tester, 'Alerts', 'setChecked', true)).ok, isTrue);
    update(() => label = 'Warnings');
    await tester.pumpAndSettle();
    expect(history.undoSource(ChangeSource.agent), isEmpty);
    expect(on['ada'], isFalse);
  });

  testWidgets('a control that turns to another record was not edited', (
    tester,
  ) async {
    final history = SdkHistory(registry);
    addTearDown(history.dispose);
    late StateSetter update;
    var id = 'ada';
    const on = {'ada': false, 'grace': true};
    await show(
      tester,
      StatefulBuilder(
        builder: (_, setState) {
          update = setState;
          return SdkObservationRecord(
            id: id,
            child: SdkSwitch(checked: on[id], child: const Text('Alerts')),
          );
        },
      ),
    );
    registry.snapshot();
    update(() => id = 'grace');
    await tester.pumpAndSettle();
    expect(registry.snapshot().single.state['checked'], true);
    expect(history.entries, isEmpty);
  });

  testWidgets('a stage restores a slider that moved to its step', (
    tester,
  ) async {
    final c = SliderController(initial: [20], step: 10);
    await show(
      tester,
      SizedBox(
        width: 200,
        child: SdkSlider(
          controller: c,
          thumbLabel: (_) => 'Volume',
          thumbBuilder: (_, _, _) => const SizedBox.square(dimension: 10),
          track: const SizedBox(height: 4),
        ),
      ),
    );
    final ref = registry.snapshot().single.ref;
    final staging = stageChanges(registry, [
      StagedChange(ref, [37], key: 'values'),
    ]);
    await tester.pump(const Duration(milliseconds: 50));
    final stage = await staging;
    expect(c.values, [40]);
    expect(await stage.revert(), isEmpty);
    expect(c.values, [20]);
  });

  testWidgets('an agent names no endless range in a calendar', (tester) async {
    final c = CalendarController(
      mode: CalendarMode.range,
      initialMonth: DateTime(2026),
    );
    await show(tester, SdkCalendar(controller: c, label: 'Stay'));
    final result = await act(tester, 'Stay', 'setValue', [
      '2026-01-01',
      '9000-01-01',
    ]);
    expect(result.status, AgentStatus.refused);
    expect(result.message, contains('up to 3660 days'));
    expect(c.value, isEmpty);
    expect(c.setValue([DateTime(2026), DateTime(2060)]), isTrue);
  });

  testWidgets('a call that is cancelled as a menu opens runs no entry', (
    tester,
  ) async {
    var ran = 0;
    final cancel = Completer<void>();
    var open = false;
    await show(
      tester,
      StatefulBuilder(
        builder: (_, setState) => SdkPrimitive(
          definition: menuPrimitive,
          options: SdkMenuOptions.declarative(
            id: 'menu',
            items: [MenuEntry('send', 'Send', onSelect: (_) => ran++)],
            open: open,
            onOpenChange: (change) {
              if (change.value) cancel.complete();
              setState(() => open = change.value);
            },
          ),
          observationLabel: 'Share',
          builder: (_) => const Text('Share'),
        ),
      ),
    );
    final run = registry.act([
      AgentStep('Share', 'select', ['Send']),
    ], cancel: cancel.future);
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect((await run).status, AgentStatus.cancelled);
    expect((open, ran), (false, 0));
  });
}
