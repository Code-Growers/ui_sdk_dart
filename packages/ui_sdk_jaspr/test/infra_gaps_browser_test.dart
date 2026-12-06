@TestOn('browser')
library;

// Ports of upstream mount-announcements.test.ts,
// focus-from-surroundings.test.ts, write-from-script.test.ts and
// input-tracking.test.ts.
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart' show Component, StatefulBuilder;
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/src/announce.dart' show listenToAnnouncements;
import 'package:ui_sdk_jaspr/src/input_source.dart';
import 'package:ui_sdk_jaspr/testing.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

// Whether the document hears keys for input sources: an untrusted keydown
// marks keyboard focus only while one is listening.
bool tracksInput() {
  web.document.dispatchEvent(
    web.KeyboardEvent('keydown', web.KeyboardEventInit(key: 'a')),
  );
  final tracking = InputSource().focusFromKeyboard;
  web.document.dispatchEvent(web.PointerEvent('pointerdown'));
  return tracking;
}

void main() {
  group('mount-announcements', () {
    test('a mounted primitive still hears announcements after another one unmounts', () async {
      final first = await mountView(div([.text('A')]));
      // One view mounts at a time, so the second hearer is one of its own.
      final second = <String>[];
      listenToAnnouncements(second.add)();
      announce('Saved');
      expect(first.announced, ['Saved']);
      expect(second, isEmpty);
      first.unmount();
    });

    test("once every mount is gone, announcements go to the page's live regions again", () async {
      (await mountView(div([.text('A')]))).unmount();
      announce('Saved');
      expect(web.document.querySelector('[data-ui-sdk-announcer]'), isNotNull);
    });
  });

  group('focus-from-surroundings', () {
    testClient(
      "a press on a button that leaves the page as it's pressed doesn't focus the field",
      (tester) async {
        tester.pumpComponent(
          SdkInputGroup.wrap(
            div([
              div(id: 'item', [
                button(id: 'remove', [.text('Remove')]),
              ]),
              input(id: 'field'),
            ]),
          ),
        );
        await pumpEventQueue();
        // A field an earlier test focused may be the element this one reuses.
        (web.document.activeElement as web.HTMLElement?)?.blur();
        final item = web.document.getElementById('item')!;
        final remove =
            web.document.getElementById('remove')! as web.HTMLElement;
        remove.addEventListener('click', ((web.Event _) => item.remove()).toJS);
        remove.click();
        expect(
          web.document.activeElement,
          isNot(web.document.getElementById('field')),
        );
      },
    );

    testClient("a press on the group's own text still focuses the field", (
      tester,
    ) async {
      tester.pumpComponent(
        SdkInputGroup.wrap(
          div([
            span(id: 'text', [.text('@')]),
            input(id: 'field'),
          ]),
        ),
      );
      await pumpEventQueue();
      (web.document.getElementById('text')! as web.HTMLElement).click();
      expect(web.document.activeElement, web.document.getElementById('field'));
    });
  });

  testClient(
    'state set from script quiets input and change on that element only',
    (tester) async {
      final written = CheckboxController(), other = CheckboxController();
      tester.pumpComponent(
        div([
          div(id: 'written', [
            SdkCheckbox(controller: written, child: .text('Written')),
          ]),
          section(id: 'other', [
            SdkCheckbox(
              id: 'other-check',
              controller: other,
              child: .text('Other'),
            ),
          ]),
        ]),
      );
      await pumpEventQueue();
      final heard = <String>[];
      for (final id in ['written', 'other']) {
        final el = web.document.getElementById(id)!;
        for (final type in ['input', 'change']) {
          el.addEventListener(
            type,
            ((web.Event _) => heard.add('$type ${el.localName}')).toJS,
          );
        }
      }
      written.setChecked(CheckState.checked);
      await pumpEventQueue();
      (web.document.getElementById('other-check')! as web.HTMLElement).click();
      await pumpEventQueue();
      expect(written.value, CheckState.checked);
      expect(heard, ['input section', 'change section']);
    },
  );

  testClient(
    'Enter and Space on a toggle rendered as a span report the keyboard',
    (tester) async {
      final sources = <ChangeSource>[];
      tester.pumpComponent(
        SdkToggle(
          id: 'bold',
          tag: 'span',
          attributes: const {'tabindex': '0'},
          onChanged: (_) => sources.add(currentChangeSource),
          child: .text('Bold'),
        ),
      );
      await pumpEventQueue();
      (web.document.getElementById('bold')! as web.HTMLElement).focus();
      await pressKeys(web.document, ['Enter', 'Space']);
      expect(sources, [ChangeSource.keyboard, ChangeSource.keyboard]);
    },
  );

  testClient(
    "a field set points at its legend's and description's author ids as they change",
    (tester) async {
      late void Function(void Function()) update;
      var title = 'profile-title', help = 'profile-help';
      tester.pumpComponent(
        StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return SdkPrimitive(
              definition: fieldSetPrimitive,
              options: const SdkFieldSetOptions(id: 's'),
              builder: (instance) {
                final set = instance.parts.set.resolve(null);
                return SdkDomPart(
                  slot: 'set',
                  tag: 'fieldset',
                  id: 's',
                  attributes: {
                    'aria-labelledby': set.labelledBy,
                    'aria-describedby': ?set.describedBy,
                  },
                  children: [
                    SdkPrimitivePart(
                      slot: 'legend',
                      properties: {'id': title},
                      builder: (_) => legend(id: title, [.text('Profile')]),
                    ),
                    SdkPrimitivePart(
                      slot: 'description',
                      properties: {'id': help},
                      builder: (_) => p(id: help, [.text('Shown to others')]),
                    ),
                  ],
                );
              },
            );
          },
        ),
      );
      await pumpEventQueue();
      await pumpEventQueue();
      final set = web.document.getElementById('s')!;
      expect(set.getAttribute('aria-labelledby'), 'profile-title');
      expect(set.getAttribute('aria-describedby'), 'profile-help');
      update(() {
        title = 'account-title';
        help = 'account-help';
      });
      await pumpEventQueue();
      await pumpEventQueue();
      expect(set.getAttribute('aria-labelledby'), 'account-title');
      expect(set.getAttribute('aria-describedby'), 'account-help');
    },
  );

  testClient(
    'a collapsible opened after it binds controls its panel once the panel mounts',
    (tester) async {
      tester.pumpComponent(
        SdkCollapsible(
          id: 'details',
          trigger: .text('Details'),
          content: .text('Panel'),
        ),
      );
      await pumpEventQueue();
      final trigger =
          web.document.querySelector('[data-slot=collapsible-trigger]')!
              as web.HTMLElement;
      // Closed, its panel isn't on the page, so it controls nothing.
      expect(web.document.getElementById('details'), isNull);
      expect(trigger.hasAttribute('aria-controls'), false);
      trigger.click();
      await pumpEventQueue();
      await pumpEventQueue();
      expect(
        trigger.getAttribute('aria-controls'),
        web.document.querySelector('[data-slot=collapsible-panel]')!.id,
      );
    },
  );

  testClient("a command's search field controls its list once it binds", (
    tester,
  ) async {
    tester.pumpComponent(
      SdkCommand(
        id: 'palette',
        label: 'Search commands',
        controller: CommandController(const [CommandItem('new', 'New file')]),
      ),
    );
    await pumpEventQueue();
    final list = web.document.querySelector('[role=listbox]')!;
    expect(list.id, isNotEmpty);
    expect(
      web.document.querySelector('input')!.getAttribute('aria-controls'),
      list.id,
    );
  });

  group('input-tracking', () {
    final cases = <String, Component Function()>{
      'collapsible': () => SdkCollapsible(
        id: 'census',
        trigger: .text('More'),
        content: .text('Details'),
      ),
      'input': () => SdkInput(id: 'census', controller: InputController()),
      'toggle group': () =>
          SdkToggleGroup(id: 'census', controller: ToggleGroupController([])),
    };
    for (final MapEntry(key: name, value: build) in cases.entries) {
      testClient('$name tracks input once its root part is bound', (
        tester,
      ) async {
        expect(tracksInput(), false);
        tester.pumpComponent(build());
        await pumpEventQueue();
        expect(tracksInput(), true);
      });
    }
  });
}
