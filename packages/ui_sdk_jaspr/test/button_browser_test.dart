@TestOn('browser')
library;

import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient('Toggle Group forwards the same DOM event to the item and group', (
    tester,
  ) async {
    late ToggleChange item;
    late ToggleGroupChange group;
    final c = ToggleGroupController([
      ToggleItem('a', 'A', onChange: (change) => item = change),
    ], onChange: (change) => group = change);
    addTearDown(c.dispose);
    tester.pumpComponent(SdkToggleGroup(id: 'controls', controller: c));
    await pumpEventQueue();
    final event = web.MouseEvent('click');
    web.document.getElementById('controls-a')!.dispatchEvent(event);
    expect(item.event, event);
    expect(group.event, event);
    expect(item.source, ChangeSource.programmatic);
    expect(c.value, ['a']);
  });

  testClient('Toggle change retains its DOM click before a veto', (
    tester,
  ) async {
    final changes = <ToggleChange>[];
    final c = ToggleController();
    tester.pumpComponent(
      SdkToggle(
        id: 'toggle-click',
        controller: c,
        onChange: (change) {
          changes.add(change);
          change.cancel();
        },
        child: .text('Mute'),
      ),
    );
    await pumpEventQueue();
    final click = web.MouseEvent('click');
    web.document.getElementById('toggle-click')!.dispatchEvent(click);
    expect(changes.single.event, click);
    expect(changes.single.reason, PressReason.press);
    expect(changes.single.source, ChangeSource.programmatic);
    expect(c.isPressed, false);
  });

  testClient(
    'agent activation uses the accessible name and the native submit path',
    (tester) async {
      final registry = ObservationRegistry();
      final barrier = Completer<void>();
      final sources = <ChangeSource>[];
      var submitted = 0;
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: form(
            events: {
              'submit': (event) {
                event.preventDefault();
                submitted++;
              },
            },
            [
              span(id: 'submit-heading', [.text('Publish release')]),
              SdkButton(
                attributes: const {'aria-labelledby': 'submit-heading'},
                type: ButtonType.submit,
                confirm: 'Publish?',
                builder: (_) => .text('Publish'),
                action: () {
                  sources.add(currentChangeSource);
                  return barrier.future;
                },
              ),
            ],
          ),
        ),
      );
      await pumpEventQueue();
      final step = AgentStep('Publish release', 'press');
      expect(registry.snapshot().single.confirm, 'Publish?');
      expect(
        (await registry.act([step])).status,
        AgentStatus.confirmationRequired,
      );
      final pending = registry.act([step], allow: (_, __) => true);
      await pumpEventQueue();
      expect(sources, [ChangeSource.agent]);
      expect(submitted, 1);
      expect(registry.snapshot().single.state['pending'], true);
      // Calls run one at a time, so a second press waits for the first.
      final next = registry.act([step]);
      barrier.complete();
      expect((await pending).status, AgentStatus.completed);
      expect(registry.snapshot().single.state['pending'], false);
      expect((await next).status, AgentStatus.confirmationRequired);
      expect(submitted, 1);
    },
  );

  testClient(
    'a button stays available while its returned dialog result is pending',
    (tester) async {
      final dialog = DialogController<void, void>();
      late ButtonAction state;
      tester.pumpComponent(
        SdkButton(
          attributes: {'id': 'launch'},
          builder: (action) {
            state = action;
            return .text('Open');
          },
          action: dialog.open,
        ),
      );
      (web.document.getElementById('launch') as web.HTMLElement).click();
      await pumpEventQueue();
      expect(dialog.isOpen, true);
      expect(state.pending, false);
      dialog.close();
    },
  );

  testClient(
    'custom roots synthesize Enter and Space once, and disabled links retain their href',
    (tester) async {
      final presses = <ChangeSource>[];
      tester.pumpComponent(
        div([
          SdkButton(
            tag: 'span',
            attributes: const {'id': 'custom'},
            builder: (_) => .text('Test'),
            action: () => presses.add(currentChangeSource),
          ),
          SdkButton(
            tag: 'a',
            attributes: const {'id': 'link', 'href': '#example'},
            disabled: true,
            builder: (_) => .text('Link'),
            action: () => fail('disabled'),
          ),
        ]),
      );
      await pumpEventQueue();
      final element = web.document.getElementById('custom')!;
      expect(element.getAttribute('role'), 'button');
      expect(element.getAttribute('tabindex'), '0');
      bool key(String type, String key, {bool repeat = false}) =>
          element.dispatchEvent(
            web.KeyboardEvent(
              type,
              web.KeyboardEventInit(
                key: key,
                repeat: repeat,
                bubbles: true,
                cancelable: true,
              ),
            ),
          );
      expect(key('keydown', 'Enter'), false);
      key('keydown', 'Enter', repeat: true);
      key('keyup', 'Enter');
      key('keydown', ' ');
      expect(presses, [ChangeSource.programmatic]);
      key('keyup', ' ');
      expect(presses, [ChangeSource.programmatic, ChangeSource.programmatic]);
      final link = web.document.getElementById('link')!;
      expect(link.hasAttribute('role'), false);
      expect(link.getAttribute('tabindex'), '-1');
      expect(
        link.dispatchEvent(
          web.MouseEvent('click', web.MouseEventInit(cancelable: true)),
        ),
        false,
      );
    },
  );
  testClient(
    'fieldset inherits except its first legend; pending submit keeps focus and blocks duplicate submissions',
    (tester) async {
      final done = Completer<void>();
      var actions = 0, submissions = 0;
      tester.pumpComponent(
        form(
          events: {
            'submit': (e) {
              e.preventDefault();
              submissions++;
            },
          },
          [
            fieldset(id: 'set', disabled: true, [
              legend([
                SdkButton(builder: (_) => .text('Legend'), action: () {}),
              ]),
              SdkButton(
                type: ButtonType.submit,
                builder: (_) => .text('Submit'),
                action: () {
                  actions++;
                  return done.future;
                },
              ),
            ]),
          ],
        ),
      );
      await pumpEventQueue();
      final set = web.document.getElementById('set')!;
      final allowed = set.querySelector('legend button')!,
          button = set.querySelector(
            ':scope > span button',
          ) as web.HTMLButtonElement;
      expect(allowed.hasAttribute('data-disabled'), false);
      expect(button.hasAttribute('data-disabled'), true);
      set.removeAttribute('disabled');
      await pumpEventQueue();
      button.focus();
      button.click();
      await pumpEventQueue();
      expect(button.getAttribute('aria-busy'), 'true');
      expect(button.getAttribute('aria-disabled'), 'true');
      expect(web.document.activeElement, button);
      button.click();
      expect([actions, submissions], [1, 1]);
      done.complete();
      await pumpEventQueue();
      expect(button.hasAttribute('data-pending'), false);
    },
  );

  testClient("an app's tabindex replaces a button's and a toggle's own", (
    tester,
  ) async {
    tester.pumpComponent(
      div([
        for (final (id, disabled, attributes) in [
          ('own', false, const <String, String>{}),
          ('own-disabled', true, const <String, String>{}),
          ('app', false, const {'tabindex': '-1'}),
          ('app-disabled', true, const {'tabindex': '0'}),
        ])
          SdkButton(
            tag: 'div',
            disabled: disabled,
            attributes: {...attributes, 'id': id},
            builder: (_) => .text(id),
          ),
        const SdkToggle(
          id: 'mute',
          tag: 'div',
          attributes: {'tabindex': '-1'},
          child: .text('Mute'),
        ),
      ]),
    );
    await pumpEventQueue();
    String? stop(String id) =>
        web.document.getElementById(id)!.getAttribute('tabindex');
    expect(stop('own'), '0');
    expect(stop('own-disabled'), '-1');
    expect(stop('app'), '-1');
    expect(stop('app-disabled'), '0');
    expect(stop('mute'), '-1');
  });
}
