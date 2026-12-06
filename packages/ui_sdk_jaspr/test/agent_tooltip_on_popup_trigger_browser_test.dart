@TestOn('browser')
library;

// Port of upstream agent-tooltip-on-popup-trigger.test.tsx: a tooltip that
// shares its label with a popover's trigger leaves the label to the popover.
import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

void main() {
  for (final open in [false, true]) {
    testClient(
      "a label a tooltip shares with its popup's trigger names the popup "
      '(tooltip open: $open)',
      (tester) async {
        final registry = ObservationRegistry();
        final opened = <bool>[];
        final popover = PopoverController<void, void>(
          onOpenChange: (change) => opened.add(change.value),
        );
        tester.pumpComponent(
          SdkObservationScope(
            registry: registry,
            child: div([
              SdkPopover<void, void>(
                id: 'colors',
                label: 'Text color',
                trigger: 'A',
                controller: popover,
                content: (_) => span([.text('Swatches')]),
              ),
              SdkTooltip<void>(
                id: 'colors-hint',
                trigger: '',
                message: 'Text color',
                externalTrigger: 'colors-trigger',
                controller: TooltipController<void>(initialOpen: open),
              ),
            ]),
          ),
        );
        await pumpEventQueue();
        expect([
          for (final component in registry.snapshot())
            if (component.label == 'Text color') component.component,
        ], open ? ['popover', 'tooltip'] : ['popover']);
        final outcome = await registry.act([
          AgentStep('Text color', 'setOpen', [true]),
        ]);
        expect(outcome.status, AgentStatus.completed, reason: outcome.message);
        expect(opened, [true]);
        expect(popover.isOpen, isTrue);
      },
    );
  }
}
