@TestOn('browser')
library;

// Jaspr's HTML elements are lowercase classes (label, form, option, a, b,
// i, p, s...), so short parameter names here shadow them on purpose.
// ignore_for_file: avoid_types_as_parameter_names

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient('plain activation stays with the focused button', (tester) async {
    final calls = <String>[];
    final registry = SdkShortcutRegistry()
      ..register(ShortcutBinding('Enter', () => calls.add('plain')))
      ..register(ShortcutBinding('Control+Enter', () => calls.add('modified')));
    tester.pumpComponent(
      SdkShortcutHost(
        registry: registry,
        child: button(id: 'save', [.text('Save')]),
      ),
    );
    await pumpEventQueue();
    final el = web.document.getElementById('save') as web.HTMLElement;
    el.focus();
    for (final ctrl in [false, true]) {
      el.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(
            key: 'Enter',
            ctrlKey: ctrl,
            bubbles: true,
            cancelable: true,
          ),
        ),
      );
    }
    expect(calls, ['modified']);
  });
  testClient('shortcut hosts dispatch only in their anchor document', (
    tester,
  ) async {
    web.HTMLIFrameElement? frame() =>
        web.document.getElementById('shortcut-frame') as web.HTMLIFrameElement?;
    var pageCalls = 0, frameCalls = 0;
    final page = SdkShortcutRegistry()
      ..register(ShortcutBinding('j', () => pageCalls++));
    final local = SdkShortcutRegistry()
      ..register(ShortcutBinding('j', () => frameCalls++));
    tester.pumpComponent(
      div([
        const Component.element(tag: 'iframe', id: 'shortcut-frame'),
        SdkShortcutHost(registry: page),
        SdkShortcutHost(
          registry: local,
          anchors: () => [?frame()?.contentDocument?.body],
        ),
      ]),
    );
    await pumpEventQueue();
    void send(web.Element target) {
      target.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: 'j', bubbles: true, cancelable: true),
        ),
      );
    }

    final document = frame()!.contentDocument!;
    final inner = document.createElement('button');
    document.body!.appendChild(inner);
    expect(inner.isConnected, isTrue);
    send(inner);
    expect((pageCalls, frameCalls), (0, 1));
    send(web.document.body!);
    expect((pageCalls, frameCalls), (1, 1));
  });

  testClient(
    'modified Enter in command search yields to an eligible item or page shortcut',
    (tester) async {
      final heard = <String>[];
      final actions = <ActionDetails>[];
      final c = CommandController(
        const [
          CommandItem('copy', 'Copy'),
          CommandItem('save', 'Save', shortcut: 'ctrl+enter'),
        ],
        onAction: heard.add,
        onActionWithDetails: (_, details) => actions.add(details),
      );
      final registry = SdkShortcutRegistry();
      registry.register(
        ShortcutBinding('ctrl+shift+enter', () => heard.add('submit')),
      );
      registry.register(
        ShortcutBinding(
          'alt+enter',
          () => heard.add('blocked'),
          allowInInput: false,
        ),
      );
      tester.pumpComponent(
        SdkShortcutHost(
          registry: registry,
          child: SdkCommand(id: 'tools', label: 'Tools', controller: c),
        ),
      );
      await pumpEventQueue();
      final field =
          web.document.getElementById('tools-search') as web.HTMLInputElement;
      field.focus();
      for (final (ctrl, shift, alt) in [
        (true, false, false),
        (true, true, false),
        (false, false, true),
        (false, false, false),
      ]) {
        final event = web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(
            key: 'Enter',
            ctrlKey: ctrl,
            shiftKey: shift,
            altKey: alt,
            bubbles: true,
            cancelable: true,
          ),
        );
        field.dispatchEvent(event);
        await pumpEventQueue();
        expect(event.defaultPrevented, isTrue);
      }
      expect(heard, ['save', 'submit', 'copy', 'copy']);
      expect(actions.map((a) => (a.input.control, a.input.alt)), [
        (true, false),
        (false, true),
        (false, false),
      ]);
      expect(
        actions.map((a) => a.source),
        everyElement(ChangeSource.programmatic),
      );
      final click = web.MouseEvent(
        'click',
        web.MouseEventInit(bubbles: true, shiftKey: true),
      );
      web.document.getElementById('tools-command-copy')!.dispatchEvent(click);
      await pumpEventQueue();
      expect(actions.last.input.event, same(click));
      expect(actions.last.input.shift, isTrue);
    },
  );

  testClient('mounted palettes own and release their command shortcuts', (
    tester,
  ) async {
    final calls = <String>[];
    final reasons = <CommandReason>[];
    final page = CommandController(const [
      CommandItem('page', 'Page', shortcut: 'ctrl+k'),
    ], onAction: calls.add);
    final palette = CommandController([
      CommandItem(
        'tools',
        'Tools',
        children: [
          CommandItem(
            'log',
            'View log',
            shortcut: 'ctrl+k',
            onSelect: (change) => reasons.add(change.reason),
          ),
        ],
      ),
      const CommandItem('disabled', 'Disabled', shortcut: 'x', disabled: true),
    ], onAction: calls.add);
    Component view(CommandController? top) => div([
      SdkCommand(id: 'page', label: 'Page commands', controller: page),
      if (top != null)
        SdkCommand(id: 'top', label: 'More commands', controller: top),
    ]);
    late StateSetter update;
    Component tree = view(palette);
    tester.pumpComponent(
      StatefulBuilder(
        builder: (_, setState) {
          update = setState;
          return tree;
        },
      ),
    );
    Future<void> mount(Component child) async {
      update(() => tree = child);
      await pumpEventQueue();
    }

    bool press(String key, {bool ctrl = false, web.Element? target}) {
      final event = web.KeyboardEvent(
        'keydown',
        web.KeyboardEventInit(
          key: key,
          ctrlKey: ctrl,
          bubbles: true,
          cancelable: true,
        ),
      );
      (target ?? web.document.body!).dispatchEvent(event);
      return event.defaultPrevented;
    }

    await pumpEventQueue();
    expect(
      web.document
          .querySelector('#page [role=option]')!
          .getAttribute('aria-keyshortcuts'),
      'Control+K',
    );
    expect(
      press('k', ctrl: true, target: web.document.querySelector('#top input')),
      isTrue,
    );
    expect(calls, ['log']);
    expect(reasons, [CommandReason.shortcut]);
    expect(press('x'), isFalse);
    palette.replaceItems(const [CommandItem('other', 'Other', shortcut: 'j')]);
    expect(
      press('j', target: web.document.querySelector('#top input')),
      isFalse,
    );
    expect(press('j'), isTrue);
    expect(press('k', ctrl: true), isTrue);
    final replacement = CommandController(const [
      CommandItem('new', 'New', shortcut: 'n'),
    ], onAction: calls.add);
    await mount(view(replacement));
    expect(press('j'), isFalse);
    expect(press('n'), isTrue);
    await mount(view(null));
    expect(press('n'), isFalse);
    expect(calls, ['log', 'other', 'page', 'new']);
    await mount(div([]));
    expect(press('k', ctrl: true), isFalse);
    for (final c in [page, palette, replacement]) {
      c.dispose();
    }
  });

  testClient('shortcut alternatives respect editor policy for each key', (
    tester,
  ) async {
    final calls = <String>[];
    final registry = SdkShortcutRegistry()
      ..register(ShortcutBinding('/ ctrl+f', () => calls.add('find')))
      ..register(
        ShortcutBinding('ctrl+z', () => calls.add('undo'), allowInInput: false),
      )
      ..register(
        ShortcutBinding('j', () => calls.add('next'), allowInInput: true),
      );
    tester.pumpComponent(
      SdkShortcutHost(
        registry: registry,
        child: div([
          input(id: 'text'),
          input(id: 'check', type: InputType.checkbox),
          div(id: 'editor-host', []),
        ]),
      ),
    );
    await pumpEventQueue();
    bool press(web.Element target, String key, {bool ctrl = false}) {
      final event = web.KeyboardEvent(
        'keydown',
        web.KeyboardEventInit(
          key: key,
          ctrlKey: ctrl,
          bubbles: true,
          cancelable: true,
          composed: true,
        ),
      );
      target.dispatchEvent(event);
      return event.defaultPrevented;
    }

    final text = web.document.getElementById('text')!;
    final shadow = web.document
        .getElementById('editor-host')!
        .attachShadow(web.ShadowRootInit(mode: 'open'));
    final nested = web.document.createElement('input');
    shadow.appendChild(nested);
    for (final editor in [text, nested]) {
      expect(press(editor, '/'), isFalse);
      expect(press(editor, 'f', ctrl: true), isTrue);
      expect(press(editor, 'z', ctrl: true), isFalse);
      expect(press(editor, 'j'), isTrue);
    }
    expect(press(web.document.body!, 'z', ctrl: true), isTrue);
    expect(press(web.document.getElementById('check')!, '/'), isTrue);
    expect(calls, ['find', 'next', 'find', 'next', 'undo', 'find']);
  });

  testClient(
    'a native modal pauses page shortcuts while its mounted bindings stay active',
    (tester) async {
      final page = SdkShortcutRegistry(), modal = SdkShortcutRegistry();
      var calls = 0, dialogs = 0;
      page.register(ShortcutBinding('j', () => calls++));
      modal.register(ShortcutBinding('j', () => dialogs++));
      tester.pumpComponent(
        SdkShortcutHost(
          registry: page,
          child: div([
            Component.element(
              tag: 'dialog',
              id: 'layer',
              children: [
                SdkShortcutHost(
                  registry: modal,
                  child: button(id: 'inner', [.text('Inner')]),
                ),
              ],
            ),
          ]),
        ),
      );
      await pumpEventQueue();
      final dialog =
          web.document.getElementById('layer') as web.HTMLDialogElement;
      dialog.showModal();
      web.document.activeElement!.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: 'j', bubbles: true, cancelable: true),
        ),
      );
      expect(calls, 0);
      expect(dialogs, 1);
      dialog.close();
      web.document.body!.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: 'j', bubbles: true, cancelable: true),
        ),
      );
      expect(calls, 1);
      expect(dialogs, 1);
    },
  );

  testClient(
    'registered command runs from the page but plain keys preserve typing',
    (tester) async {
      var hits = 0;
      final registry = SdkShortcutRegistry();
      final commands = CommandController(
        const [CommandItem('log', 'View log', shortcut: 'j')],
        onAction: (_) {
          hits++;
        },
      );
      final stop = commands.registerShortcuts(registry);
      tester.pumpComponent(
        SdkShortcutHost(
          registry: registry,
          child: input(id: 'editor'),
        ),
      );
      await pumpEventQueue();
      web.KeyboardEvent press() => web.KeyboardEvent(
        'keydown',
        web.KeyboardEventInit(key: 'j', bubbles: true, cancelable: true),
      );
      web.document.getElementById('editor')!.dispatchEvent(press());
      expect(hits, 0);
      final event = press();
      web.document.body!.dispatchEvent(event);
      expect(event.defaultPrevented, true);
      expect(hits, 1);
      stop();
      web.document.body!.dispatchEvent(press());
      expect(hits, 1);
    },
  );

  bool press(String key, {web.Element? target, bool ctrl = false}) {
    final event = web.KeyboardEvent(
      'keydown',
      web.KeyboardEventInit(
        key: key,
        ctrlKey: ctrl,
        bubbles: true,
        cancelable: true,
      ),
    );
    (target ?? web.document.body!).dispatchEvent(event);
    return event.defaultPrevented;
  }

  testClient('a page shares the steps of a sequence across its shortcuts', (
    tester,
  ) async {
    final ran = <String>[];
    final page = SdkShortcutRegistry()
      ..register(ShortcutBinding('g then i', () => ran.add('inbox')))
      ..register(ShortcutBinding('ctrl+k then s', () => ran.add('save')));
    final panel = SdkShortcutRegistry()
      ..register(ShortcutBinding('g', () => ran.add('go')))
      ..register(ShortcutBinding('i', () => ran.add('info')));
    tester.pumpComponent(
      div([
        SdkShortcutHost(registry: page),
        SdkShortcutHost(registry: panel),
        button(
          id: 'handles',
          events: {'keydown': (e) => e.preventDefault()},
          [.text('Handles keys')],
        ),
      ]),
    );
    await pumpEventQueue();
    expect(press('g'), isTrue);
    expect(ran, isEmpty);
    expect(press('i'), isTrue);
    expect(ran, ['inbox']);
    // A key that a control handles ends the sequence, and "g" runs.
    press('g');
    press('i', target: web.document.getElementById('handles'));
    expect(ran, ['inbox', 'go']);
    press('i');
    expect(ran, ['inbox', 'go', 'info']);
    // A first step held with a modifier is claimed from the browser.
    expect(press('k', ctrl: true), isTrue);
    press('s');
    expect(ran.last, 'save');
    press('g');
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    expect(ran.last, 'go');
  });

  testClient('triggers open on a sequence and leave out aria-keyshortcuts', (
    tester,
  ) async {
    final dialog = DialogController<Object?, Object?>();
    final popover = PopoverController<Object?, Object?>();
    final menu = SdkMenuController(const [MenuEntry('copy', 'Copy')]);
    tester.pumpComponent(
      div([
        SdkDialogTrigger(
          id: 'dialog-trigger',
          dialogId: 'dialog',
          label: 'Dialog',
          shortcut: 'g then d',
          controller: dialog,
        ),
        SdkPopover(
          id: 'popover',
          trigger: 'Popover',
          label: 'Popover',
          triggerShortcut: 'g then p ctrl+p',
          controller: popover,
          content: (_) => const .text('Content'),
        ),
        SdkMenu(
          id: 'menu',
          label: 'Menu',
          triggerShortcut: 'g then m',
          controller: menu,
        ),
      ]),
    );
    await pumpEventQueue();
    String? keys(String id) =>
        web.document.getElementById(id)!.getAttribute('aria-keyshortcuts');
    expect(keys('dialog-trigger'), isNull);
    expect(keys('popover-trigger'), 'Control+P');
    expect(keys('menu-trigger'), isNull);
    press('g');
    press('d');
    expect(dialog.isOpen, isTrue);
    expect(popover.isOpen, isFalse);
    dialog.close();
    press('g');
    press('p');
    expect(popover.isOpen, isTrue);
    popover.close();
    press('g');
    press('m');
    expect(menu.open, isTrue);
    menu.setOpen(false);
  });
}
