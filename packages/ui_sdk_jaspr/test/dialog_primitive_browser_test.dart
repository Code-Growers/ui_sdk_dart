@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

Component _dialog(DialogParts parts, {required bool describe}) {
  final title = parts.title.resolve(null);
  final description = parts.description.resolve(null);
  const props = DialogCloseProps(value: 'done');
  final close = parts.close.resolve(props);
  return div([
    SdkDomPart(
      slot: 'trigger',
      tag: 'button',
      id: 'open',
      attributes: {
        'type': 'button',
        'aria-haspopup': 'dialog',
        'aria-expanded':
            '${parts.trigger.resolve(const DialogTriggerProps(id: 'open')).open}',
      },
      events: {
        'click': (_) =>
            parts.trigger.resolve(const DialogTriggerProps(id: 'open')).press(),
      },
      children: [Component.text('Open')],
    ),
    button(id: 'elsewhere', [Component.text('Elsewhere')]),
    SdkDialogPart(
      children: [
        SdkDomPart(
          slot: 'title',
          tag: 'h2',
          id: title.id,
          children: [Component.text('Settings')],
        ),
        // A registered description part describes the content.
        if (describe)
          SdkPrimitivePart(
            slot: 'description',
            builder: (_) => p(id: description.id, [
              Component.text('Change your settings.'),
            ]),
          ),
        input(id: 'field', attributes: {'type': 'text'}),
        SdkDomPart(
          slot: 'close',
          tag: 'button',
          id: 'close',
          attributes: {
            'type': 'button',
            if (close.pending) 'aria-busy': 'true',
          },
          events: {'click': (_) => parts.close.resolve(props).press()},
          children: [Component.text('Done')],
        ),
      ],
    ),
  ]);
}

void main() {
  testClient('a placed viewport keeps its closed content mounted', (
    tester,
  ) async {
    final controller = SdkDialogController();
    tester.pumpComponent(
      SdkPrimitive(
        definition: dialogPrimitive,
        options: SdkDialogOptions(
          id: 'retained-viewport',
          controller: controller,
        ),
        builder: (_) => const SdkDialogPart(
          label: 'Preview',
          viewport: DialogViewportProps(placed: true, keepMounted: true),
          viewportAttributes: {'data-preview': ''},
          children: [Component.element(tag: 'input', id: 'retained-field')],
        ),
      ),
    );
    await pumpEventQueue();
    final viewport = web.document.getElementById('retained-viewport')!;
    final field =
        web.document.getElementById('retained-field') as web.HTMLInputElement;
    expect(viewport.hasAttribute('data-preview'), isTrue);
    expect(viewport.hasAttribute('hidden'), isTrue);
    field.value = 'Draft';
    controller.open();
    await pumpEventQueue();
    expect(viewport.hasAttribute('hidden'), isFalse);
    controller.close();
    await pumpEventQueue();
    expect(viewport.hasAttribute('hidden'), isTrue);
    expect(web.document.getElementById('retained-field'), same(field));
    expect(field.value, 'Draft');
  });

  testClient(
    'an authored dialog opens, labels, traps, dismisses and returns focus',
    (tester) async {
      final results = <Object?>[];
      late void Function(void Function()) update;
      var describe = true;
      tester.pumpComponent(
        StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return SdkPrimitive(
              definition: dialogPrimitive,
              options: SdkDialogOptions.declarative(
                id: 'settings',
                onOpenChange: (change) {
                  if (!change.value) results.add(change.returnValue);
                },
              ),
              builder: (instance) =>
                  _dialog(instance.parts, describe: describe),
            );
          },
        ),
      );
      await pumpEventQueue();
      web.HTMLElement el(String id) =>
          web.document.getElementById(id) as web.HTMLElement;
      final panel = el('settings') as web.HTMLDialogElement;
      expect(panel.open, isFalse);
      expect(el('open').getAttribute('data-dialog-trigger'), 'settings');

      el('open').focus();
      el('open').click();
      await pumpEventQueue();
      expect(panel.open, isTrue);
      expect(panel.matches(':modal'), isTrue);
      expect(el('open').getAttribute('aria-expanded'), 'true');
      expect(panel.getAttribute('aria-labelledby'), 'settings-title');
      expect(panel.getAttribute('aria-describedby'), 'settings-description');
      expect(panel.getAttribute('data-slot'), 'content');

      el('field').focus();
      web.document.activeElement!.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: 'Escape', bubbles: true, cancelable: true),
        ),
      );
      await pumpEventQueue();
      expect(panel.open, isFalse);
      expect(web.document.activeElement, el('open'), reason: 'Focus returns.');
      expect(results, [null]);

      el('open').click();
      await pumpEventQueue();
      el('close').click();
      await pumpEventQueue();
      expect(panel.open, isFalse);
      expect(results, [null, 'done']);

      update(() => describe = false);
      await pumpEventQueue();
      await pumpEventQueue();
      expect(panel.hasAttribute('aria-describedby'), isFalse);
    },
  );

  testClient('an authored alert dialog focuses its close part', (tester) async {
    tester.pumpComponent(
      SdkPrimitive(
        definition: alertDialogPrimitive,
        options: const SdkDialogOptions.declarative(id: 'confirm'),
        builder: (instance) => _dialog(instance.parts, describe: false),
      ),
    );
    await pumpEventQueue();
    final panel = web.document.getElementById('confirm') as web.HTMLElement;
    (web.document.getElementById('open') as web.HTMLElement).click();
    await pumpEventQueue();
    expect(panel.getAttribute('role'), 'alertdialog');
    expect(panel.getAttribute('aria-modal'), 'true');
    expect(web.document.activeElement?.id, 'close');
  });

  // Port of upstream final-focus-same-change.test.ts (Vue and Angular): a
  // parent that sets the content's final focus and closes it through `open`
  // in one change gets that final focus, not the one the content had.
  for (final handoff in [false, true]) {
    testClient(
      'a close through open uses the final focus set in the same change '
      '(${handoff ? 'elsewhere' : 'trigger'})',
      (tester) async {
        var open = false, elsewhere = false;
        late void Function(void Function()) update;
        tester.pumpComponent(
          StatefulBuilder(
            builder: (_, setState) {
              update = setState;
              return SdkPrimitive(
                definition: dialogPrimitive,
                options: SdkDialogOptions.declarative(
                  id: 'same',
                  open: open,
                  onOpenChange: (change) => setState(() => open = change.value),
                ),
                builder: (instance) => div([
                  SdkDomPart(
                    slot: 'trigger',
                    tag: 'button',
                    id: 'same-open',
                    attributes: {'type': 'button'},
                    children: [Component.text('Open')],
                  ),
                  button(id: 'same-elsewhere', [Component.text('Elsewhere')]),
                  SdkDialogPart(
                    finalFocusSelector: elsewhere
                        ? '#same-elsewhere'
                        : '#same-open',
                    children: [
                      button(
                        id: 'same-close',
                        events: {
                          'click': (_) => update(() {
                            elsewhere = handoff;
                            open = false;
                          }),
                        },
                        [Component.text('Close')],
                      ),
                    ],
                  ),
                ]),
              );
            },
          ),
        );
        await pumpEventQueue();
        web.HTMLElement el(String id) =>
            web.document.getElementById(id) as web.HTMLElement;
        el('same-open').focus();
        update(() => open = true);
        await pumpEventQueue();
        expect((el('same') as web.HTMLDialogElement).open, isTrue);
        el('same-close')
          ..focus()
          ..click();
        for (var i = 0; i < 4; i++) {
          await pumpEventQueue();
          await Future<void>.delayed(const Duration(milliseconds: 16));
        }
        expect((el('same') as web.HTMLDialogElement).open, isFalse);
        expect(
          web.document.activeElement?.id,
          handoff ? 'same-elsewhere' : 'same-open',
        );
      },
    );
  }
}
