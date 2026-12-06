@TestOn('browser')
library;

// Port of the upstream agent-closed-popup-name.test.ts case for a menu that
// opens only from context areas: closed, it still has a name a step can use.
// Upstream names it by its content's aria-label. A Dart menu is named by its
// `label` whether it has a trigger or only context areas, open or closed.
import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

void main() {
  testClient(
    'a closed menu opened only from context areas is named by its label',
    (tester) async {
      final registry = ObservationRegistry();
      final canvas = SdkMenuController(const [MenuEntry('paste', 'Paste')]);
      final row = SdkMenuController(const [MenuEntry('rename', 'Rename')]);
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: div([
            SdkMenu(
              id: 'canvas',
              label: 'Canvas actions',
              controller: canvas,
              contextTrigger: true,
              keepMounted: true,
            ),
            SdkMenu(
              id: 'row',
              label: 'Actions for notes.md',
              controller: row,
              contextTrigger: true,
              keepMounted: true,
            ),
          ]),
        ),
      );
      await pumpEventQueue();
      expect(
        [
          for (final component in registry.snapshot())
            if (component.component == 'menu') component.label,
        ],
        ['Canvas actions', 'Actions for notes.md'],
      );
      final outcome = await registry.act([
        AgentStep('Actions for notes.md', 'setOpen', [true]),
      ]);
      expect(outcome.status, AgentStatus.completed, reason: outcome.message);
      expect(row.open, isTrue);
    },
  );
}
