@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

void main() {
  for (final kind in ['dialog', 'popover']) {
    testClient(
      'an agent that opens a modal $kind finds what it covers out of reach in the next step',
      (tester) async {
        final registry = ObservationRegistry();
        final dialog = DialogController<void, void>();
        final popover = PopoverController<void, void>();
        var presses = 0;
        tester.pumpComponent(
          SdkObservationScope(
            registry: registry,
            child: div([
              SdkButton(
                action: () => presses++,
                builder: (_) => const .text('Accept'),
              ),
              if (kind == 'dialog')
                SdkDialog<void, void>(
                  id: 'share',
                  title: 'Share',
                  trigger: 'Share',
                  controller: dialog,
                  content: (_) => const .text('Settings'),
                )
              else
                SdkPopover<void, void>(
                  id: 'share',
                  label: 'Share',
                  trigger: 'Share',
                  controller: popover,
                  modal: true,
                  content: (_) => const .text('Settings'),
                ),
            ]),
          ),
        );
        await pumpEventQueue();
        final result = await registry.act([
          AgentStep('Share', 'setOpen', [true]),
          AgentStep('Accept', 'press'),
        ]);
        expect(result.status, AgentStatus.covered);
        expect(presses, 0);
        expect(dialog.isOpen || popover.isOpen, isTrue);
      },
    );
  }
}
