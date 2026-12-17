import 'dart:async';
import 'package:fake_async/fake_async.dart';
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('Escape passes an acknowledged but held submenu to its parent', () {
    final requests = <SubmenuCloseReason>[];
    var veto = true;
    final controller = SdkMenuController(
      const [MenuEntry('sub', 'Options', kind: MenuEntryKind.submenu)],
      initialOpen: true,
      keepsSubmenuOpen: (_) => true,
      onSubmenuClose: (_, change) {
        requests.add(change.reason);
        if (veto) change.cancel();
      },
    );
    addTearDown(controller.dispose);
    controller.enter('sub');
    expect(controller.escape(), isFalse);
    expect(controller.escape(), isFalse);
    expect(controller.path, ['sub']);
    veto = false;
    expect(controller.escape(), isTrue);
    expect(controller.path, ['sub']);
    expect(controller.escape(), isTrue);
    expect(controller.open, isFalse);
    expect(requests, [
      SubmenuCloseReason.escape,
      SubmenuCloseReason.escape,
      SubmenuCloseReason.escape,
      SubmenuCloseReason.parentClose,
    ]);

    controller.setOpen(true);
    controller.enter('sub');
    expect(controller.escape(), isTrue);
    expect(controller.syncSubmenuClosed('sub'), isTrue);
    expect(controller.open, isTrue);
    expect(controller.path, isEmpty);
  });
  test('an item and its menu action share the initiating source', () async {
    final selections = <ActionSelection<MenuReason>>[];
    final actions = <ActionDetails>[];
    var veto = false;
    final c = SdkMenuController([
      MenuEntry(
        'run',
        'Run',
        shortcut: 'ctrl+r',
        onSelect: (selection) {
          selections.add(selection);
          if (veto) selection.cancel();
        },
      ),
    ], onActionWithDetails: (_, details) => actions.add(details));
    final registry = SdkShortcutRegistry();
    c.registerShortcuts(registry);
    registry.dispatch(
      ShortcutPress('r', control: true, event: Object()),
      apple: false,
    );
    await Future<void>.delayed(Duration.zero);
    expect(actions.single, same(selections.single.details));
    expect(actions.single.source, ChangeSource.keyboard);
    expect(actions.single.input.event, isNull);
    c.setOpen(true);
    veto = true;
    await withChangeSource(ChangeSource.agent, () => c.choose('run'));
    expect(selections.last.source, ChangeSource.agent);
    expect(actions, hasLength(1));
    expect(c.open, isTrue);
    c.dispose();
  });

  test(
    'a canceled opening reports the restored menu payload with its original reason',
    () {
      var veto = false;
      final heard = <(Object?, MenuReason)>[];
      final c = SdkMenuController(
        const [],
        onPayloadChange: (event) {
          heard.add((event.value, event.reason));
          if (veto && event.value == 'old') event.cancel();
        },
        onOpenChange: (event) {
          if (veto) event.cancel();
        },
      );
      c.triggerFrom('first', payload: 'old');
      c.close();
      veto = true;
      c.triggerFrom('second', payload: 'new');
      expect(c.open, isFalse);
      expect(c.payload, 'old');
      expect(heard, [
        ('old', MenuReason.trigger),
        ('new', MenuReason.trigger),
        ('old', MenuReason.trigger),
      ]);
      veto = false;
      c.triggerFrom('first', payload: 'old');
      expect(c.open, isTrue);
      expect(heard.length, 3);
      c.dispose();
    },
  );

  test(
    'cancelled menu requests leave focus, payload and other openings alone',
    () async {
      final requests = <bool>[];
      final c = SdkMenuController(const [
        MenuEntry('a', 'A'),
        MenuEntry('b', 'B'),
      ], onOpenChange: (e) => requests.add(e.value));
      final expired = PopupOpenSignal()..cancel();
      expect((await c.show(signal: expired)).reason, MenuReason.imperative);
      expect(requests, isEmpty);
      final old = PopupOpenSignal();
      final first = c.show(signal: old, payload: 'first');
      c.close();
      final live = PopupOpenSignal();
      final next = withChangeSource(
        ChangeSource.keyboard,
        () => c.show(signal: live, payload: 'second'),
      );
      old.cancel();
      final skipped = c.show(
        signal: expired,
        focus: MenuFocus.last,
        payload: 'ignored',
      );
      expect(skipped, isNot(same(next)));
      expect((c.open, c.active, c.payload), (true, 'a', 'second'));
      expect(awaitsAction(next), isFalse);
      live.cancel();
      expect(c.open, isFalse);
      expect(await next, (
        reason: MenuReason.imperative,
        source: ChangeSource.programmatic,
        value: null,
      ));
      expect((await first).reason, MenuReason.imperative);
      expect(requests, [true, false, true, false]);
      c.dispose();
    },
  );

  test(
    'menu opening signals share a session and go through the owner on close',
    () async {
      var veto = true;
      final requests = <bool>[];
      final c = SdkMenuController(
        const [],
        controlledOpen: false,
        onOpenChange: (e) {
          requests.add(e.value);
          if (!e.value && veto) e.cancel();
        },
      );
      final first = PopupOpenSignal(), second = PopupOpenSignal();
      final result = c.show(signal: first);
      c.syncOpen(true);
      expect(c.show(signal: first), same(result));
      expect(c.show(signal: second), same(result));
      first.cancel();
      first.cancel();
      expect(requests, [true, false]);
      expect(c.open, isTrue);
      veto = false;
      second.cancel();
      expect(requests, [true, false, false]);
      expect(c.open, isTrue);
      c.syncOpen(false);
      expect((await result).reason, MenuReason.imperative);
      c.dispose();
    },
  );

  test(
    'an open menu moves only for an accepted payload or trigger takeover',
    () async {
      const AnchorBox first = (x: 10, y: 20, width: 30, height: 40);
      const AnchorBox next = (x: 80, y: 70, width: 60, height: 50);
      final c = SdkMenuController(
        const [],
        onPayloadChange: (e) {
          if (e.value == 'refused') e.cancel();
        },
      );
      final result = c.show(anchor: first, payload: 'first');
      c.show(anchor: next);
      c.show(anchor: next, payload: 'first');
      c.show(anchor: next, payload: 'refused');
      expect(c.anchor, first);
      c.show(anchor: next, payload: 'next');
      expect(c.anchor, next);
      c.triggerFrom(
        'context',
        payload: 'context',
        toggle: false,
        reason: MenuReason.contextTrigger,
      );
      expect(c.anchor, isNull);
      final previousFocus = c.focusRevision;
      c.triggerFrom(
        'context',
        toggle: false,
        reason: MenuReason.contextTrigger,
      );
      expect(c.focusRevision, previousFocus + 1);
      expect(c.openingFocus, MenuFocus.popup);
      c.show(anchor: next, payload: 'next');
      c.triggerFrom(
        'context',
        payload: 'context',
        toggle: false,
        reason: MenuReason.contextTrigger,
      );
      expect((c.anchor, c.payload), (null, 'context'));
      c.show(anchor: first, payload: 'first');
      c.close();
      expect(c.anchor, isNull);
      expect((await result).reason, MenuReason.imperative);
      c.dispose();
    },
  );

  test(
    'setOpen and toggle clear the last payload before reporting their open reason',
    () async {
      final payloadChanges = <(Object?, MenuReason)>[],
          openChanges = <(bool, MenuReason, Object?)>[];
      late SdkMenuController c;
      c = SdkMenuController(
        const [],
        onPayloadChange: (e) => payloadChanges.add((e.value, e.reason)),
        onOpenChange: (e) => openChanges.add((e.value, e.reason, c.payload)),
      );
      for (final open in [
        () => c.setOpen(true, reason: MenuReason.trigger),
        () => c.toggle(reason: MenuReason.trigger),
      ]) {
        final first = c.show(payload: 'Ada');
        c.close();
        await first;
        expect(c.payload, 'Ada');
        payloadChanges.clear();
        openChanges.clear();
        expect(open(), isTrue);
        expect(payloadChanges, [(null, MenuReason.imperative)]);
        expect(openChanges, [(true, MenuReason.trigger, null)]);
        expect(c.toggle(), isTrue);
        expect(c.open, isFalse);
      }
      c.dispose();
    },
  );

  test(
    'menu callers share the close result across payload updates and owner confirmation',
    () async {
      final payloads = <Object?>[], requests = <bool>[];
      final c = SdkMenuController(
        const [MenuEntry('one', 'One')],
        controlledOpen: false,
        onOpenChange: (e) => requests.add(e.value),
        onPayloadChange: (e) {
          payloads.add(e.value);
          if (e.value == 'refused') e.cancel();
        },
      );
      final first = c.show(payload: 'first');
      expect(c.open, isFalse);
      expect(identical(c.show(), first), isTrue);
      c.syncOpen(true);
      c.triggerFrom('second', payload: 'second');
      expect(identical(c.show(payload: 'refused'), first), isTrue);
      expect(c.payload, 'second');
      expect(identical(c.show(payload: null), first), isTrue);
      expect((c.activeTrigger, c.payload), ('second', null));
      var settled = false;
      first.then((_) => settled = true);
      withChangeSource(
        ChangeSource.keyboard,
        () => c.close(value: 'picked', reason: MenuReason.item),
      );
      await Future<void>.delayed(Duration.zero);
      expect(settled, isFalse);
      expect(requests, [true, false]);
      c.syncOpen(false);
      expect(await first, (
        reason: MenuReason.item,
        source: ChangeSource.keyboard,
        value: 'picked',
      ));
      expect(payloads, ['first', 'second', 'refused', null]);
      final next = c.show(payload: 'late');
      c.syncOpen(false);
      expect((await next).reason, MenuReason.imperative);
      expect(c.payload, isNull);
      c.dispose();
    },
  );

  test(
    'a refused open rolls its payload back, and the final view or controller settles waiters',
    () async {
      var veto = true;
      final c = SdkMenuController(
        const [],
        onOpenChange: (e) {
          if (e.value && veto) e.cancel();
        },
      );
      expect((await c.show(payload: 'vetoed')).reason, MenuReason.imperative);
      expect(c.payload, isNull);
      veto = false;
      final detachA = c.attachView(), detachB = c.attachView();
      final pending = c.show();
      detachA();
      expect(c.show(), same(pending));
      detachB();
      expect((await pending).reason, MenuReason.unmount);
      final afterDetach = c.show();
      c.dispose();
      expect((await afterDetach).reason, MenuReason.unmount);
      expect((await c.show()).reason, MenuReason.unmount);
    },
  );

  test(
    'another trigger adopts the open menu without restarting its current action or submenu',
    () async {
      final done = Completer<void>();
      final openChanges = <bool>[], payloads = <Object?>[];
      final c = SdkMenuController(
        [
          MenuEntry(
            'sub',
            'Options',
            kind: MenuEntryKind.submenu,
            children: [
              MenuEntry('first', 'First'),
              MenuEntry('run', 'Run', onSelect: (_) => done.future),
            ],
          ),
        ],
        onOpenChange: (e) => openChanges.add(e.value),
        onPayloadChange: (e) {
          payloads.add(e.value);
          if (e.value == 'veto') e.cancel();
        },
      );
      c.triggerFrom('a', payload: 'Ada');
      c.enter('sub');
      c.highlight('run');
      final running = c.choose();
      c.triggerFrom('b', payload: 'veto');
      expect((c.activeTrigger, c.payload, c.active), ('b', 'Ada', 'run'));
      expect(c.path, ['sub']);
      expect(c.pending('run'), isTrue);
      expect(openChanges, [true]);
      done.complete();
      await running;
      expect(openChanges, [true, false]);
      c.triggerFrom('a', payload: 'Ada');
      expect(payloads, ['Ada', 'veto']);
      c.dispose();
    },
  );

  test(
    'only a held opening press can activate a leaf in the same menu session',
    () {
      final calls = <String>[], reasons = <MenuReason>[];
      final entries = [
        const MenuEntry('run', 'Run', closeOnSelect: false),
        const MenuEntry('locked', 'Locked', disabled: true),
        const MenuEntry('sub', 'Options', kind: MenuEntryKind.submenu),
      ];
      final c = SdkMenuController(
        entries,
        onAction: calls.add,
        onOpenChange: (e) => reasons.add(e.reason),
      );
      const origin = (x: 2.0, y: 3.0);
      MenuTriggerPress open(String trigger) =>
          c.pressTrigger(trigger, time: Duration.zero, point: origin)!;
      void release(
        MenuTriggerPress press,
        int ms, {
        String? item,
        bool trigger = false,
      }) => press.release(
        time: Duration(milliseconds: ms),
        point: origin,
        overTrigger: trigger,
        insideMenu: item != null,
        item: item == null ? null : (depth: 0, id: item),
      );
      final quick = open('primary');
      expect(c.active, isNull);
      c.replaceEntries(entries);
      expect(c.active, isNull);
      release(quick, 199, item: 'run');
      expect(calls, isEmpty);
      final detached = open('detached');
      release(detached, 200, item: 'run');
      release(detached, 201, item: 'run');
      expect(calls, ['run']);
      release(open('primary'), 200, item: 'locked');
      release(open('detached'), 200, item: 'sub');
      expect(c.path, isEmpty);
      release(open('primary'), 200, trigger: true);
      expect(c.open, isTrue);
      final old = open('detached');
      c.setOpen(false);
      final fresh = open('detached');
      release(old, 220, item: 'run');
      expect(calls, ['run']);
      release(fresh, 220);
      expect(c.open, isFalse);
      expect(reasons.last, MenuReason.triggerRelease);
      expect(c.restoreFocusOnClose, isFalse);
      c.dispose();
    },
  );

  test(
    'crossing toward a submenu defers sibling hover until the pointer rests',
    () {
      fakeAsync((clock) {
        final c = SdkMenuController(const [
          MenuEntry(
            'page',
            'Page',
            kind: MenuEntryKind.submenu,
            children: [MenuEntry('inside', 'Inside')],
          ),
          MenuEntry('sibling', 'Sibling'),
        ], initialOpen: true);
        final pointer = MenuPointer(c);
        c.enter('page');
        const panel = (x: 100.0, y: 0.0, width: 50.0, height: 100.0);
        pointer.leave(0, 'page', (x: 0, y: 30));
        pointer.move(0, 'sibling', (x: 40, y: 40), childPanel: panel);
        clock.elapse(const Duration(milliseconds: 99));
        expect(c.path, ['page']);
        pointer.enterPanel(1);
        clock.elapse(const Duration(milliseconds: 50));
        expect(c.path, ['page']);
        pointer.leave(0, 'page', (x: 0, y: 30));
        pointer.move(0, 'sibling', (x: 45, y: 40), childPanel: panel);
        clock.elapse(const Duration(milliseconds: 100));
        expect(c.path, isEmpty);
        expect(c.active, 'sibling');
        pointer.move(0, 'page', (x: 45, y: 40));
        expect(c.active, 'sibling');
        pointer.move(0, 'page', (x: 46, y: 40), sheet: true);
        clock.elapse(const Duration(seconds: 1));
        expect(c.active, 'page');
        expect(c.path, isEmpty);
        pointer.dispose();
        c.dispose();
      });
    },
  );
  test(
    'checkable menu items stay open by default and honor explicit dismissal',
    () async {
      const pin = MenuEntry('pin', 'Pin', kind: MenuEntryKind.checkbox);
      const small = MenuEntry(
        'small',
        'Small',
        kind: MenuEntryKind.radio,
        group: 'size',
      );
      const large = MenuEntry(
        'large',
        'Large',
        kind: MenuEntryKind.radio,
        group: 'size',
        closeOnSelect: true,
      );
      final c = SdkMenuController(const [
        pin,
        small,
        large,
        MenuEntry('run', 'Run'),
      ], initialOpen: true);
      await c.choose('pin');
      expect(c.checked(pin), isTrue);
      expect(c.open, isTrue);
      await c.choose('small');
      expect(c.checked(small), isTrue);
      expect(c.open, isTrue);
      await c.choose('large');
      expect(c.checked(large), isTrue);
      expect(c.open, isFalse);
      c.setOpen(true);
      await c.choose('large');
      expect(c.open, isFalse);
      c.setOpen(true);
      await c.choose('run');
      expect(c.open, isFalse);
      c.dispose();
    },
  );

  test(
    'a failing callback releases a menu action for retry before its sibling settles',
    () async {
      final slow = Completer<void>();
      final first = Completer<void>();
      var attempts = 0;
      late SdkMenuController c;
      c = SdkMenuController(
        [
          MenuEntry(
            'run',
            'Run',
            onSelect: (_) {
              attempts++;
              if (attempts == 1) {
                unawaited(c.choose('run'));
                return slow.future;
              }
            },
          ),
        ],
        initialOpen: true,
        onAction: (_) {
          if (attempts == 1) return first.future;
        },
      );
      final request = c.choose('run');
      expect(c.pending('run'), isTrue);
      expect(attempts, 1);
      first.completeError(StateError('root action failed'));
      await request;
      expect(c.pending('run'), isFalse);
      expect(c.open, isTrue);
      expect(c.error('run'), isA<StateError>());
      await c.choose('run');
      expect(c.open, isFalse);
      expect(c.error('run'), isNull);
      slow.completeError(StateError('late item failure'));
      await Future<void>.delayed(Duration.zero);
      expect(c.error('run'), isNull);
      c.dispose();
    },
  );

  test(
    'checkbox and radio changes honor local vetoes and controlled owners',
    () async {
      final events = <String>[];
      bool localVeto = true, rootVeto = false;
      const compact = MenuEntry(
        'size-small',
        'Small',
        kind: MenuEntryKind.radio,
        radioValue: 'small',
        closeOnSelect: false,
      );
      const roomy = MenuEntry(
        'size-large',
        'Large',
        kind: MenuEntryKind.radio,
        radioValue: 'large',
        closeOnSelect: false,
      );
      const other = MenuEntry(
        'other-small',
        'Small',
        kind: MenuEntryKind.radio,
        radioValue: 'small',
        closeOnSelect: false,
      );
      List<MenuEntry> data(bool checked, String? size) => [
        MenuEntry(
          'pin',
          'Pin',
          kind: MenuEntryKind.checkbox,
          checked: checked,
          closeOnSelect: false,
          onCheckedChange: (e) {
            events.add('item ${e.value}');
            if (localVeto) e.cancel();
          },
        ),
        MenuRadioGroup(
          'size',
          'Size',
          controlled: true,
          value: size,
          children: const [compact, roomy],
          onValueChange: (e) {
            events.add('group ${e.value}');
            if (localVeto) e.cancel();
          },
        ),
        const MenuRadioGroup(
          'other',
          'Other',
          initialValue: 'small',
          children: [other],
        ),
      ];
      final c = SdkMenuController(
        data(false, null),
        initialOpen: true,
        onCheckedChange: (id, e) {
          events.add('$id ${e.value}');
          if (rootVeto) e.cancel();
        },
        onRadioChange: (group, e) {
          events.add('$group ${e.value}');
          if (rootVeto) e.cancel();
        },
      );
      expect(c.checked(other), isTrue);
      await c.choose('pin');
      await c.choose(compact.id);
      expect(events, ['item true', 'group small']);
      localVeto = false;
      for (final veto in [true, false]) {
        rootVeto = veto;
        events.clear();
        await c.choose('pin');
        await c.choose(compact.id);
        expect(events, ['item true', 'pin true', 'group small', 'size small']);
        expect(c.checked(c.entries.first), isFalse);
        expect(c.checked(compact), isFalse);
      }
      c.replaceEntries(data(true, 'small'));
      expect(c.checked(c.entries.first), isTrue);
      expect(c.checked(compact), isTrue);
      expect(c.checked(roomy), isFalse);
      expect(c.checked(other), isTrue);
      c.dispose();
    },
  );

  test(
    'groups preserve panel order, shortcut scope and submenu paths on replacement',
    () async {
      const file = MenuEntry(
        'files',
        'Files',
        kind: MenuEntryKind.group,
        children: [
          MenuEntry('new', 'New'),
          MenuEntry(
            'inner',
            '',
            kind: MenuEntryKind.group,
            children: [
              MenuEntry(
                'recent',
                'Recent',
                kind: MenuEntryKind.submenu,
                children: [
                  MenuEntry(
                    'open',
                    'Open',
                    shortcut: 'ctrl+o',
                    closeOnSelect: false,
                  ),
                ],
              ),
            ],
          ),
        ],
      );
      final calls = <String>[];
      final c = SdkMenuController(
        const [file, MenuEntry('exit', 'Exit')],
        initialOpen: true,
        onAction: calls.add,
      );
      final registry = SdkShortcutRegistry();
      c.registerShortcuts(registry);
      expect(c.items.map((row) => row.id), ['new', 'recent', 'exit']);
      expect(c.active, 'new');
      c.move(1);
      expect(c.active, 'recent');
      expect(c.enter('recent'), isTrue);
      c.replaceEntries(const [file]);
      expect(c.path, ['recent']);
      expect(
        registry.dispatch(
          const ShortcutPress('o', control: true),
          apple: false,
        ),
        isTrue,
      );
      expect(calls, ['open']);
      expect(c.back(), isTrue);
      await c.choose('files');
      expect(c.open, isTrue);
      expect(calls, ['open']);
      c.dispose();
    },
  );

  test(
    'data updates retain menu choices and replace shortcuts atomically',
    () async {
      final calls = <String>[];
      const check = MenuEntry(
        'check',
        'Check',
        kind: MenuEntryKind.checkbox,
        closeOnSelect: false,
      );
      const radio = MenuEntry(
        'radio',
        'Radio',
        kind: MenuEntryKind.radio,
        group: 'test',
        closeOnSelect: false,
      );
      List<MenuEntry> tree(String value) => [
        MenuEntry(
          'page',
          'Page',
          kind: MenuEntryKind.submenu,
          children: [
            check,
            radio,
            MenuEntry(value, value, shortcut: value, closeOnSelect: false),
          ],
        ),
      ];
      final menu = SdkMenuController(
        tree('a'),
        onAction: calls.add,
        initialOpen: true,
      );
      final registry = SdkShortcutRegistry();
      final detach = menu.registerShortcuts(registry);
      bool press(String key) =>
          registry.dispatch(ShortcutPress(key), apple: false);
      expect(menu.enter('page'), isTrue);
      await menu.choose('check');
      await menu.choose('radio');
      menu.highlight('a');
      menu.replaceEntries(tree('b'));
      expect(menu.path, ['page']);
      expect(menu.active, 'check');
      expect(menu.checked(check), isTrue);
      expect(menu.checked(radio), isTrue);
      expect(press('a'), isFalse);
      expect(press('b'), isTrue);
      expect(() => menu.replaceEntries([check, check]), throwsArgumentError);
      expect(menu.path, ['page']);
      expect(press('b'), isTrue);
      menu.replaceEntries(const [MenuEntry('root', 'Root', shortcut: 'r')]);
      expect(menu.path, isEmpty);
      expect(menu.active, 'root');
      expect(press('b'), isFalse);
      menu.setOpen(false);
      menu.itemShortcuts = false;
      expect(press('r'), isFalse);
      menu.itemShortcuts = true;
      expect(press('r'), isTrue);
      expect(calls, ['b', 'b', 'root']);
      menu.dispose();
      expect(press('r'), isFalse);
      detach();
    },
  );

  test(
    'an action removed during execution cannot close the replacement menu',
    () async {
      final done = Completer<void>();
      final menu = SdkMenuController([
        MenuEntry('run', 'Run', onSelect: (_) => done.future),
      ], initialOpen: true);
      final press = menu.choose('run');
      expect(menu.pending('run'), isTrue);
      menu.replaceEntries(const []);
      menu.replaceEntries(const [MenuEntry('run', 'Retry')]);
      expect(menu.pending('run'), isFalse);
      done.complete();
      await press;
      expect(menu.open, isTrue);
      expect(menu.error('run'), isNull);
      menu.dispose();
    },
  );

  test(
    'controlled menus preserve the requested keyboard edge until opening',
    () {
      late SdkMenuController c;
      var immediate = false, veto = false;
      c = SdkMenuController(
        const [MenuEntry('one', 'First'), MenuEntry('two', 'Last')],
        controlledOpen: false,
        onOpenChange: (event) {
          if (immediate) c.syncOpen(event.value);
          if (veto) event.cancel();
        },
      );
      c.triggerFrom('keyboard', last: true);
      expect(c.open, isFalse);
      c.syncOpen(true);
      expect(c.active, 'two');
      c.syncOpen(false);
      immediate = true;
      c.triggerFrom('keyboard', last: true);
      expect(c.active, 'two');
      c.syncOpen(false);
      veto = true;
      c.triggerFrom('keyboard', last: true);
      expect(c.open, isFalse);
      c.syncOpen(true);
      expect(c.active, 'one');
      c.syncOpen(false);
      veto = false;
      immediate = false;
      c.triggerFrom('keyboard', last: true);
      c.syncOpen(true, last: false);
      expect(c.active, 'one');
      c.dispose();
    },
  );

  test(
    'owner acknowledgment preserves hover focus and a trigger press adopts the open menu',
    () {
      final reasons = <MenuReason>[];
      final edit = SdkMenuController(
        const [MenuEntry('one', 'First'), MenuEntry('two', 'Last')],
        controlledOpen: false,
        onOpenChange: (event) => reasons.add(event.reason),
      );
      final bar = MenubarController([
        MenubarEntry('file', 'File', SdkMenuController([], initialOpen: true)),
        MenubarEntry('edit', 'Edit', edit),
      ]);
      bar.pointAt('edit');
      expect(reasons, [MenuReason.triggerHover]);
      expect(bar.open, 'file');
      edit.syncOpen(true);
      expect((bar.open, edit.active), ('edit', null));
      expect(edit.triggerFrom('edit-button', keepHovered: true), isTrue);
      expect((edit.open, edit.active), (true, null));
      edit.move(-1);
      expect(edit.active, 'two');
      edit.syncOpen(false);
      edit.setOpen(true);
      edit.syncOpen(true);
      expect(edit.active, 'one');
      bar.dispose();
    },
  );

  test(
    'vertical menubar uses the facing panel edge and cancels pending switches on close',
    () {
      fakeAsync((clock) {
        final file = SdkMenuController([]), edit = SdkMenuController([]);
        final bar = MenubarController([
          MenubarEntry('file', 'File', file),
          MenubarEntry('edit', 'Edit', edit),
        ], vertical: true);
        final pointer = MenubarPointer(bar);
        const panel = (x: 100.0, y: 0.0, width: 80.0, height: 100.0);
        void cross() {
          pointer.leave('file', (x: 60, y: 50));
          pointer.point(
            'edit',
            (x: 80, y: 55),
            panel,
            () => bar.pointAt('edit'),
          );
        }

        file.setOpen(true);
        cross();
        expect(bar.open, 'file');
        file.setOpen(false);
        clock.elapse(const Duration(milliseconds: 300));
        expect(bar.open, isNull);
        file.setOpen(true);
        cross();
        pointer.point('edit', (x: 65, y: 58), panel, () => bar.pointAt('edit'));
        expect(bar.open, 'edit');
        pointer.dispose();
        bar.dispose();
      });
    },
  );

  test(
    'a refused switch keeps the menu open and arrow navigation resumes beside a held disabled trigger',
    () {
      bool veto = true;
      final file = SdkMenuController(
        [],
        onOpenChange: (change) {
          if (!change.value && veto) change.cancel();
        },
      );
      final bar = MenubarController([
        MenubarEntry('file', 'File', file),
        MenubarEntry('help', 'Help', SdkMenuController([]), disabled: true),
        MenubarEntry('view', 'View', SdkMenuController([])),
      ]);
      bar.activate('file', openMenu: true);
      expect(bar.pointAt('help'), isFalse);
      expect((bar.open, bar.held), ('file', null));
      veto = false;
      expect(bar.pointAt('help'), isTrue);
      expect((bar.open, bar.active), (null, 'help'));
      bar.move(1);
      expect((bar.active, bar.held), ('view', null));
      bar.dispose();
    },
  );

  test(
    'menubar does not open a second menu when the first vetoes or awaits its owner',
    () {
      var veto = true;
      final first = SdkMenuController(
        const [MenuEntry('one', 'One')],
        controlledOpen: true,
        onOpenChange: (change) {
          if (veto) change.cancel();
        },
      );
      final second = SdkMenuController(const [MenuEntry('two', 'Two')]);
      final bar = MenubarController([
        MenubarEntry('first', 'First', first),
        MenubarEntry('second', 'Second', second),
      ]);
      expect(second.setOpen(true), false);
      expect((first.open, second.open, bar.open), (true, false, 'first'));
      veto = false;
      expect(second.setOpen(true), false);
      first.syncOpen(false);
      expect(second.setOpen(true), true);
      expect((first.open, second.open, bar.open), (false, true, 'second'));
      bar.dispose();
    },
  );

  test(
    'a host back request closes the whole menu and reports its reason',
    () async {
      final c = SdkMenuController(const [
        MenuEntry(
          'sub',
          'Options',
          kind: MenuEntryKind.submenu,
          children: [MenuEntry('run', 'Run')],
        ),
      ]);
      final result = c.show();
      c.enter('sub');
      expect(c.close(reason: MenuReason.back), isTrue);
      expect((await result).reason, MenuReason.back);
      expect(c.open, isFalse);
      expect(c.path, isEmpty);
      c.dispose();
    },
  );

  test('controlled menu requests, dismissal refusal and item vetoes', () async {
    var actions = 0;
    final refused = <MenuReason>[], requests = <bool>[];
    final c = SdkMenuController(
      [
        MenuEntry('stay', 'Stay', onSelect: (e) => e.cancel()),
        const MenuEntry('run', 'Run'),
      ],
      controlledOpen: false,
      onOpenChange: (e) => requests.add(e.value),
      dismissible: false,
      onDismissAttempt: refused.add,
      onAction: (_) {
        actions++;
      },
    );
    expect(c.setOpen(true), true);
    expect(c.open, false);
    c.syncOpen(true);
    expect(c.setOpen(false, reason: MenuReason.escape), false);
    expect(c.setOpen(false, reason: MenuReason.focusOut), isFalse);
    expect(c.setOpen(false, reason: MenuReason.windowBlur), isFalse);
    expect(c.close(reason: MenuReason.back), isFalse);
    expect(refused, [MenuReason.escape, MenuReason.back]);
    await c.choose();
    expect(actions, 0);
    await c.choose('run');
    expect(actions, 1);
    expect(requests, [true, false]);
    expect(c.open, true);
    c.syncOpen(false);
    expect(c.active, isNull);
  });

  test(
    'submenu choices, disabled traversal and cancellable checkbox changes',
    () async {
      final c = SdkMenuController(
        const [
          MenuEntry('off', 'Off', disabled: true),
          MenuEntry(
            'more',
            'More',
            kind: MenuEntryKind.submenu,
            children: [
              MenuEntry(
                'check',
                'Check',
                kind: MenuEntryKind.checkbox,
                closeOnSelect: false,
              ),
              MenuEntry('next', 'Next'),
            ],
          ),
        ],
        onCheckedChange: (_, change) {
          if (!change.value) change.cancel();
        },
      );
      c.setOpen(true);
      expect(c.active, 'off');
      await c.choose();
      expect(c.open, isTrue);
      expect(c.path, isEmpty);
      c.move(1);
      expect(c.active, 'more');
      await c.choose();
      expect(c.active, 'check');
      await c.choose();
      await c.choose();
      expect(c.checked(c.items.first), true);
      c.type('n');
      expect(c.active, 'next');
      c.back();
      expect(c.active, 'more');
    },
  );
  test('an older async action cannot close a reopened menu', () async {
    final work = Completer<void>();
    int calls = 0;
    final c = SdkMenuController(
      const [MenuEntry('run', 'Run')],
      onAction: (_) {
        calls++;
        return work.future;
      },
    );
    c.setOpen(true);
    final pending = c.choose();
    await c.choose();
    expect(calls, 1);
    expect(c.pending('run'), true);
    c.setOpen(false);
    c.setOpen(true);
    work.complete();
    await pending;
    expect(c.open, true);
    expect(c.pending('run'), false);
  });
  test('open menubar switches across disabled triggers', () {
    final a = SdkMenuController(const [MenuEntry('one', 'One')]),
        b = SdkMenuController(const [MenuEntry('two', 'Two')]);
    final bar = MenubarController([
      MenubarEntry('a', 'A', a),
      MenubarEntry('skip', 'Skip', SdkMenuController([]), disabled: true),
      MenubarEntry('b', 'B', b),
    ]);
    bar.activate('a', openMenu: true);
    bar.move(1);
    expect(a.open, false);
    expect(b.open, true);
    expect(bar.active, 'b');
    b.setOpen(false);
    expect(bar.open, null);
    bar.dispose();
  });
}
