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
  testClient(
    'an authored field reads native validity and describes its control',
    (tester) async {
      tester.pumpComponent(
        form(id: 'form', [
          SdkPrimitive(
            definition: fieldPrimitive,
            options: const SdkFieldOptions(id: 'email', required: true),
            builder: (instance) {
              final parts = instance.parts;
              final root = parts.root.resolve(null);
              final control = parts.control.resolve(null);
              final missing = parts.error.resolve(
                const FieldPartProps(
                  id: 'missing',
                  match: FieldValidity.valueMissing,
                ),
              );
              return SdkDomPart(
                slot: 'root',
                tag: 'div',
                id: 'root',
                attributes: {
                  if (root.invalid) 'data-invalid': '',
                  if (root.focused) 'data-focused': '',
                },
                children: [
                  SdkDomPart(
                    slot: 'control',
                    tag: 'input',
                    id: control.id,
                    attributes: {
                      'type': 'email',
                      if (control.required) 'required': '',
                      if (control.describedBy case final ids?)
                        'aria-describedby': ids,
                    },
                  ),
                  SdkPrimitivePart(
                    slot: 'description',
                    builder: (_) => p(id: 'email-description', [
                      Component.text('Work address'),
                    ]),
                  ),
                  SdkPrimitivePart(
                    slot: 'error',
                    properties: const {
                      'id': 'missing',
                      'match': 'valueMissing',
                    },
                    builder: (_) => p(
                      id: 'missing',
                      attributes: {if (!missing.visible) 'hidden': ''},
                      [Component.text('Required')],
                    ),
                  ),
                ],
              );
            },
          ),
        ]),
      );
      await pumpEventQueue();
      web.HTMLElement el(String id) =>
          web.document.getElementById(id) as web.HTMLElement;
      final input = el('email') as web.HTMLInputElement;
      expect(input.getAttribute('aria-describedby'), 'email-description');

      input.focus();
      // A browser without window focus moves focus without focus events.
      if (!web.document.hasFocus()) {
        input.dispatchEvent(
          web.FocusEvent('focusin', web.FocusEventInit(bubbles: true)),
        );
      }
      await pumpEventQueue();
      expect(el('root').hasAttribute('data-focused'), isTrue);

      expect((el('form') as web.HTMLFormElement).checkValidity(), isFalse);
      await pumpEventQueue();
      expect(el('root').hasAttribute('data-invalid'), isTrue);
      expect(el('missing').hasAttribute('hidden'), isFalse);
      expect(
        input.getAttribute('aria-describedby'),
        'email-description missing',
      );

      input.value = 'ada@example.com';
      input.dispatchEvent(web.Event('input', web.EventInit(bubbles: true)));
      await pumpEventQueue();
      expect(el('root').hasAttribute('data-invalid'), isFalse);
      expect(el('missing').hasAttribute('hidden'), isTrue);

      input.value = '';
      (el('form') as web.HTMLFormElement).checkValidity();
      await pumpEventQueue();
      expect(el('root').hasAttribute('data-invalid'), isTrue);
      (el('form') as web.HTMLFormElement).reset();
      await pumpEventQueue();
      await Future<void>.delayed(Duration.zero);
      await pumpEventQueue();
      expect(el('root').hasAttribute('data-invalid'), isFalse);
    },
  );

  // Ports of upstream field-popup-control.test.
  final menu = SdkMenuController(const [MenuEntry('smile', 'Smile')]);
  final popups = <String, Component Function(Component)>{
    'popover': (child) => SdkPopover(
      id: 'emoji',
      controller: SdkPopoverController(initialOpen: true),
      label: 'Emoji',
      trigger: 'Add emoji',
      content: (_) => child,
    ),
    'dialog': (child) => SdkDialog(
      id: 'emoji',
      controller: SdkDialogController(initialOpen: true),
      title: 'Emoji',
      trigger: 'Add emoji',
      content: (_) => child,
    ),
    'menu': (child) => SdkMenu(
      id: 'emoji',
      label: 'Add emoji',
      controller: menu,
      itemBuilder: (_, _, _) => child,
    ),
  };
  for (final MapEntry(key: name, value: popup) in popups.entries) {
    testClient(
      'a field names its own plain input, not one inside a $name, and keeps an error there',
      (tester) async {
        tester.pumpComponent(
          SdkPrimitive(
            definition: fieldPrimitive,
            options: const SdkFieldOptions(
              id: 'message',
              name: 'message',
              invalid: true,
            ),
            builder: (instance) => SdkDomPart(
              slot: 'root',
              tag: 'div',
              id: 'root',
              attributes: {
                'data-described': ?instance.parts.control
                    .resolve(null)
                    .describedBy,
              },
              children: [
                popup(
                  Component.fragment([
                    input(id: 'search'),
                    SdkPrimitivePart(
                      slot: 'error',
                      properties: const {'id': 'short'},
                      builder: (_) => p(id: 'short', [.text('Too short')]),
                    ),
                  ]),
                ),
                input(id: 'message'),
              ],
            ),
          ),
        );
        await pumpEventQueue();
        if (name == 'menu') {
          menu.show().ignore();
          await pumpEventQueue();
        }
        web.Element el(String id) => web.document.getElementById(id)!;
        expect(el('root').contains(el('search')), isTrue);
        expect(el('search').getAttribute('name'), isNull);
        expect(el('message').getAttribute('name'), 'message');
        expect(el('root').getAttribute('data-described'), 'short');
      },
    );
  }

  testClient('an authored field set disables nested primitives', (
    tester,
  ) async {
    late void Function(void Function()) update;
    var locked = false;
    tester.pumpComponent(
      StatefulBuilder(
        builder: (_, setState) {
          update = setState;
          return SdkPrimitive(
            definition: fieldSetPrimitive,
            options: SdkFieldSetOptions(id: 'ship', disabled: locked),
            builder: (instance) {
              final set = instance.parts.set.resolve(null);
              return SdkDomPart(
                slot: 'set',
                tag: 'fieldset',
                id: 'ship',
                attributes: {
                  'aria-labelledby': set.labelledBy,
                  if (set.disabled) 'disabled': '',
                },
                children: [
                  SdkPrimitivePart(
                    slot: 'legend',
                    builder: (_) =>
                        legend(id: 'ship-legend', [Component.text('Shipping')]),
                  ),
                  SdkPrimitive(
                    definition: inputPrimitive,
                    options: const SdkInputOptions.declarative(),
                    builder: (input) {
                      final view = input.parts.root.resolve(null);
                      return SdkDomPart(
                        slot: 'root',
                        tag: 'input',
                        id: 'street',
                        attributes: {if (view.disabled) 'data-disabled': ''},
                      );
                    },
                  ),
                ],
              );
            },
          );
        },
      ),
    );
    await pumpEventQueue();
    final street = web.document.getElementById('street') as web.HTMLElement;
    expect(street.hasAttribute('data-disabled'), isFalse);
    update(() => locked = true);
    await pumpEventQueue();
    await pumpEventQueue();
    expect(
      web.document.getElementById('ship')!.hasAttribute('disabled'),
      isTrue,
    );
    expect(street.hasAttribute('data-disabled'), isTrue);
  });

  testClient('an authored input group clears and refocuses its input', (
    tester,
  ) async {
    final controller = InputController(initial: 'abc');
    tester.pumpComponent(
      SdkPrimitive(
        definition: inputGroupPrimitive,
        options: SdkInputGroupOptions(controller: controller),
        builder: (instance) {
          final clear = instance.parts.clear.resolve(null);
          return SdkDomPart(
            slot: 'group',
            tag: 'div',
            children: [
              input(id: 'search', value: controller.value),
              if (clear.visible)
                SdkDomPart(
                  slot: 'clear',
                  tag: 'button',
                  id: 'clear',
                  attributes: const {'type': 'button'},
                  events: {'click': (_) => clear.press()},
                ),
            ],
          );
        },
      ),
    );
    await pumpEventQueue();
    (web.document.getElementById('clear') as web.HTMLElement).click();
    await pumpEventQueue();
    expect(controller.value, '');
    expect(web.document.activeElement?.id, 'search');
    expect(web.document.getElementById('clear'), isNull);
  });
}
