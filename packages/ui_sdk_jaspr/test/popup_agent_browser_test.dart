@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient(
    'popover targets follow the live panel label and a unique trigger',
    (tester) async {
      final registry = ObservationRegistry();
      final popup = PopoverController<void, void>();
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: div([
            SdkPopover(
              id: 'group-panel',
              label: 'Summary',
              trigger: 'See details',
              controller: popup,
              content: (_) => button([.text('Dismiss')]),
            ),
            SdkPopoverTrigger(
              id: 'more',
              popoverId: 'group-panel',
              controller: popup,
              child: .text('More'),
            ),
          ]),
        ),
      );
      await pumpEventQueue();
      AgentComponent snapshot() =>
          registry.snapshot(component: 'popover').single;
      final ref = snapshot().ref;
      final panel = web.document.getElementById('group-panel')!;
      expect(snapshot().label, 'Summary');
      panel.setAttribute('aria-label', 'Release details');
      expect(
        (await registry.act([
          AgentStep('Release details', 'setOpen', [true]),
        ])).status,
        AgentStatus.completed,
      );
      await pumpEventQueue();
      expect(popup.isOpen, isTrue);
      panel.removeAttribute('aria-label');
      expect(snapshot().label, isNull);
      web.document
          .getElementById('more')!
          .removeAttribute('data-popover-owner');
      expect(snapshot().label, 'See details');
      expect(snapshot().ref, ref);
    },
  );

  testClient('a portalled dialog keeps the section of its owner', (
    tester,
  ) async {
    final registry = ObservationRegistry();
    final drafts = DialogController<String, String>();
    final account = DialogController<String, String>();
    tester.pumpComponent(
      SdkObservationScope(
        registry: registry,
        child: div([
          div(id: 'section-overlays', []),
          section(
            attributes: {'aria-label': 'Drafts'},
            [
              SdkDialog(
                id: 'draft-dialog',
                title: 'Details',
                trigger: 'Open details',
                controller: drafts,
                container: '#section-overlays',
                content: (_) => .text('Draft details'),
              ),
            ],
          ),
          section(
            attributes: {'aria-label': 'Account'},
            [
              SdkDialog(
                id: 'account-dialog',
                title: 'Details',
                trigger: 'Open details',
                controller: account,
                container: '#section-overlays',
                content: (_) => .text('Account details'),
              ),
            ],
          ),
        ]),
      ),
    );
    await pumpEventQueue();
    final open = await registry.act([
      AgentStep('Account > Details', 'setOpen', [true]),
    ]);
    expect(open.status, AgentStatus.completed);
    expect(account.isOpen, isTrue);
    expect(drafts.isOpen, isFalse);
    await pumpEventQueue();
    expect(
      web.document.querySelector('#section-overlays #account-dialog'),
      isNotNull,
    );
    final close = await registry.act([
      AgentStep('Account > Details', 'setOpen', [false]),
    ]);
    expect(close.status, AgentStatus.completed);
    expect(account.isOpen, isFalse);
  });

  testClient('agent opener checks all attached dialog and popover triggers', (
    tester,
  ) async {
    final registry = ObservationRegistry();
    final sources = <ChangeSource>[];
    final dialog = DialogController<String, String>(
      onOpenChange: (_) => sources.add(currentChangeSource),
    );
    final popover = PopoverController<String, String>(
      onOpenChange: (_) => sources.add(currentChangeSource),
    );
    final triggerless = DialogController<String, String>();
    tester.pumpComponent(
      SdkObservationScope(
        registry: registry,
        child: div([
          fieldset(disabled: true, [
            SdkDialog(
              id: 'agent-dialog',
              title: 'Details',
              trigger: 'Open details',
              controller: dialog,
              content: (_) => .text('Details'),
            ),
          ]),
          SdkPopover(
            id: 'tips:report',
            label: 'Report',
            trigger: 'Open report',
            disabled: true,
            focusableWhenDisabled: true,
            controller: popover,
            content: (_) => .text('Report'),
          ),
          fieldset(id: 'detached-popup-triggers', disabled: true, [
            SdkDialogTrigger(
              id: 'detached-dialog',
              dialogId: 'agent-dialog',
              label: 'More details',
              payload: 'detached',
              controller: dialog,
            ),
            SdkPopoverTrigger(
              id: 'detached-popover',
              popoverId: 'tips:report',
              payload: 'detached',
              controller: popover,
              child: .text('More about the report'),
            ),
          ]),
          SdkDialog(
            id: 'agent-triggerless',
            title: 'Triggerless',
            controller: triggerless,
            content: (_) => .text('Triggerless'),
          ),
        ]),
      ),
    );
    await pumpEventQueue();
    final triggerGroup = web.document.getElementById(
      'detached-popup-triggers',
    ) as web.HTMLFieldSetElement;
    for (final (label, controller) in [
      ('Details', dialog),
      ('Report', popover),
    ]) {
      final open = AgentStep(label, 'setOpen', [true]);
      final close = AgentStep(label, 'setOpen', [false]);
      expect((await registry.act([open])).status, AgentStatus.unavailable);
      expect(controller.isOpen, false);
      triggerGroup.disabled = false;
      expect(
        (await registry.act(
          [open],
          allow: (_, _) async {
            triggerGroup.disabled = true;
            return true;
          },
        )).status,
        AgentStatus.unavailable,
      );
      expect(controller.isOpen, false);
      triggerGroup.disabled = false;
      expect((await registry.act([open])).status, AgentStatus.completed);
      expect(controller.isOpen, true);
      expect(controller.payload, 'detached');
      await pumpEventQueue();
      triggerGroup.disabled = true;
      expect((await registry.act([close])).status, AgentStatus.completed);
      expect(controller.isOpen, false);
      await pumpEventQueue();
    }
    expect(
      (await registry.act([
        AgentStep('Triggerless', 'setOpen', [true]),
      ])).status,
      AgentStatus.completed,
    );
    expect(triggerless.isOpen, true);
    expect(sources, List.filled(4, ChangeSource.agent));
  });

  testClient('agent choice popups use the enabled control that opens them', (
    tester,
  ) async {
    const options = [SelectOption('draft', 'Draft')];
    final registry = ObservationRegistry();
    final select = SelectController(options);
    final combo = ComboboxController(options);
    final date = DatePickerController();
    tester.pumpComponent(
      SdkObservationScope(
        registry: registry,
        child: div([
          fieldset(id: 'choice-fieldset', disabled: true, [
            SdkSelect(
              id: 'agent-select',
              label: 'Status',
              placeholder: 'Choose status',
              controller: select,
            ),
            SdkCombobox(id: 'agent-combo', label: 'Choice', controller: combo),
          ]),
          SdkDatePicker(id: 'agent-date', label: 'Date', controller: date),
        ]),
      ),
    );
    await pumpEventQueue();
    Future<AgentStatus> open(String label) async => (await registry.act([
      AgentStep(label, 'setOpen', [true]),
    ])).status;
    expect(await open('Status'), AgentStatus.unavailable);
    expect(await open('Choice'), AgentStatus.unavailable);
    expect(select.isOpen, false);
    expect(combo.isOpen, false);

    final triggerGroup = web.document.getElementById(
      'choice-fieldset',
    ) as web.HTMLFieldSetElement;
    triggerGroup.disabled = false;
    expect(await open('Choice'), AgentStatus.completed);
    expect(combo.isOpen, true);
    combo.dismiss(imperative: true);
    expect(await open('Status'), AgentStatus.completed);
    expect(select.isOpen, true);
    select.dismiss();
    await pumpEventQueue();

    final dateTrigger = web.document.getElementById(
      'agent-date-trigger',
    ) as web.HTMLButtonElement;
    dateTrigger.disabled = true;
    expect(await open('Date'), AgentStatus.refused);
    expect(date.isOpen, false);
    dateTrigger.disabled = false;
    expect(await open('Date'), AgentStatus.completed);
    expect(date.isOpen, true);
  });
}
