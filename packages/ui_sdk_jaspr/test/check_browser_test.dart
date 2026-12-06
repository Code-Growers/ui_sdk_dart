@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart' show StatefulBuilder;
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;
import 'package:universal_web/js_interop.dart';

void main() {
  testClient(
    'controls bound in a template follow the form that adopts their nodes',
    (tester) async {
      final text = InputController(initial: 'draft'),
          check = CheckboxController();
      var resets = 0, mounted = false;
      late void Function(bool) display;
      tester.pumpComponent(
        div([
          form(id: 'adopting-form', []),
          form(id: 'unrelated-form', []),
          div(id: 'template-mount', [
            StatefulBuilder(
              builder: (_, setState) {
                display = (value) => setState(() => mounted = value);
                return div([
                  if (mounted) ...[
                    SdkInput(
                      id: 'draft-title',
                      controller: text,
                      name: 'title',
                      onReset: () => resets++,
                    ),
                    SdkCheckbox(
                      id: 'adopted-check',
                      controller: check,
                      name: 'approved',
                      child: .text('Approved'),
                    ),
                  ],
                ]);
              },
            ),
          ]),
        ]),
      );
      await pumpEventQueue();
      final slot = web.document.getElementById('template-mount')!,
          parent = slot.parentNode!;
      final template =
          web.document.createElement('template') as web.HTMLTemplateElement;
      final owner =
          web.document.getElementById('adopting-form') as web.HTMLFormElement;
      final unrelated =
          web.document.getElementById('unrelated-form') as web.HTMLFormElement;
      template.content.appendChild(slot);
      try {
        display(true);
        await pumpEventQueue();
        final field =
            slot.querySelector('[name=title]') as web.HTMLInputElement;
        final proxy =
            slot.querySelector('[name=approved]') as web.HTMLInputElement;
        expect(field.ownerDocument, template.content.ownerDocument);
        expect(field.ownerDocument, isNot(web.document));
        owner.appendChild(slot);
        expect(field.form, owner);
        expect(proxy.form, owner);
        text.setValue('edited');
        check.setChecked(CheckState.checked);
        unrelated.reset();
        await pumpEventQueue();
        expect(
          (text.value, check.value, resets),
          ('edited', CheckState.checked, 0),
        );
        final cancel = ((web.Event event) => event.preventDefault()).toJS;
        owner.addEventListener('reset', cancel);
        owner.reset();
        await pumpEventQueue();
        owner.removeEventListener('reset', cancel);
        expect((field.value, proxy.checked, resets), ('edited', true, 0));
        owner.reset();
        await pumpEventQueue();
        expect(
          (text.value, check.value, resets),
          ('draft', CheckState.unchecked, 1),
        );
        expect((field.value, proxy.checked), ('draft', false));
        display(false);
        await pumpEventQueue();
        text.setValue('unmounted');
        check.setChecked(CheckState.checked);
        owner.reset();
        await pumpEventQueue();
        expect(
          (text.value, check.value, resets),
          ('unmounted', CheckState.checked, 1),
        );
      } finally {
        parent.appendChild(slot);
      }
    },
  );

  testClient(
    'checkbox indicator and switch thumb expose their live visual states',
    (tester) async {
      final check = CheckboxController(), toggle = SwitchController();
      tester.pumpComponent(
        div([
          SdkCheckbox(
            id: 'check',
            controller: check,
            child: .text('Check'),
            indicatorBuilder: (state) => .text(state.name),
          ),
          SdkSwitch(
            id: 'switch',
            controller: toggle,
            child: .text('Switch'),
            thumbBuilder: (on) => .text(on ? 'On' : 'Off'),
          ),
        ]),
      );
      await pumpEventQueue();
      const indicator = '[data-slot=checkbox-indicator]',
          thumb = '[data-slot=switch-thumb]';
      expect(web.document.querySelector(indicator), isNull);
      expect(
        web.document.querySelector(thumb)!.hasAttribute('data-unchecked'),
        true,
      );
      check.sync(CheckState.mixed);
      toggle.toggle();
      await pumpEventQueue();
      expect(
        web.document
            .querySelector(indicator)!
            .hasAttribute('data-indeterminate'),
        true,
      );
      expect(
        web.document.querySelector(thumb)!.hasAttribute('data-checked'),
        true,
      );
      expect(
        web.document.querySelector(thumb)!.getAttribute('aria-hidden'),
        'true',
      );
    },
  );

  testClient(
    'fieldset disables group actions while the first legend remains interactive',
    (tester) async {
      final registry = ObservationRegistry(),
          tags = ToggleGroupController(const [ToggleItem('a', 'A')]);
      final checks = CheckboxGroupController(const [
        CheckboxChoice('a', 'A'),
        CheckboxChoice('b', 'B', disabled: true),
      ]);
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: fieldset(id: 'owner', [
            legend([
              SdkCheckboxGroup(
                id: 'checks',
                label: 'Choices',
                controller: checks,
              ),
            ]),
            SdkToggleGroup(id: 'tags', label: 'Tags', controller: tags),
          ]),
        ),
      );
      await pumpEventQueue();
      final parent = web.document.getElementById('owner')!;
      parent.setAttribute('disabled', '');
      await pumpEventQueue();
      expect(
        registry.snapshot(component: 'toggle-group').single.actions,
        isEmpty,
      );
      expect(
        (await registry.act([
          AgentStep('Choices', 'setAll', [true]),
        ])).status,
        AgentStatus.completed,
      );
      expect(checks.value, ['a']);
      parent.removeAttribute('disabled');
      await pumpEventQueue();
      expect(
        (await registry.act([
          AgentStep('Tags', 'toggle', ['a']),
        ])).status,
        AgentStatus.completed,
      );
      expect(tags.value, ['a']);
    },
  );

  testClient(
    'mixed checkbox validates, submits its value, resets and respects a disabled fieldset',
    (tester) async {
      final c = CheckboxController(initial: CheckState.mixed, required: true);
      tester.pumpComponent(
        form(id: 'owner', [
          fieldset(id: 'group', [
            SdkCheckbox(
              id: 'mark',
              controller: c,
              name: 'mark',
              formValue: 'done',
              child: .text('Reviewed'),
            ),
          ]),
        ]),
      );
      await pumpEventQueue();
      final f = web.document.getElementById('owner') as web.HTMLFormElement,
          button = web.document.getElementById('mark') as web.HTMLButtonElement;
      expect(f.checkValidity(), false);
      button.click();
      await pumpEventQueue();
      expect(f.checkValidity(), true);
      expect((web.FormData(f).get('mark') as JSString).toDart, 'done');
      f.reset();
      await pumpEventQueue();
      expect(c.value, CheckState.mixed);
      expect(f.checkValidity(), false);
      web.document.getElementById('group')!.setAttribute('disabled', '');
      await pumpEventQueue();
      expect(c.toggle(), false);
      expect(f.checkValidity(), true);
    },
  );
  testClient(
    'parent selects enabled children and group validation uses their submitted values',
    (tester) async {
      final c = CheckboxGroupController(const [
        CheckboxChoice('a', 'A'),
        CheckboxChoice('b', 'B', disabled: true),
        CheckboxChoice('c', 'C'),
      ], required: true);
      tester.pumpComponent(
        form(id: 'owner', [
          SdkCheckboxGroup(
            id: 'sections',
            label: 'Sections',
            parentLabel: 'All',
            controller: c,
            name: 'section',
          ),
        ]),
      );
      await pumpEventQueue();
      final f = web.document.getElementById('owner') as web.HTMLFormElement;
      expect(f.checkValidity(), false);
      (web.document.getElementById('sections-parent') as web.HTMLButtonElement)
          .click();
      await pumpEventQueue();
      expect(c.value, ['a', 'c']);
      expect(c.parentState, CheckState.mixed);
      expect(f.checkValidity(), true);
      expect(
        web.FormData(f)
            .getAll('section')
            .toDart
            .map((v) => (v as JSString).toDart),
        ['a', 'c'],
      );
      f.reset();
      await pumpEventQueue();
      expect(c.value, isEmpty);
      expect(f.checkValidity(), false);
    },
  );

  testClient(
    'a checkbox and a switch are native buttons, a tab stop without a tabindex',
    (tester) async {
      tester.pumpComponent(
        div([
          SdkCheckbox(id: 'remember', child: .text('Remember me')),
          SdkSwitch(id: 'alerts', child: .text('Alerts')),
          SdkCheckbox(id: 'locked', disabled: true, child: .text('Locked')),
        ]),
      );
      await pumpEventQueue();
      for (final id in ['remember', 'alerts', 'locked']) {
        final el = web.document.getElementById(id) as web.HTMLElement;
        expect(el.tagName, 'BUTTON', reason: id);
        expect(el.hasAttribute('tabindex'), isFalse, reason: id);
      }
      expect(
        (web.document.getElementById('remember') as web.HTMLElement).tabIndex,
        0,
      );
    },
  );
}
