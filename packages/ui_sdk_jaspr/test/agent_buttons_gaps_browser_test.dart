@TestOn('browser')
library;

// Ports of upstream agent.test.ts cases about buttons a press names by their
// text: a toast's and a toolbar's, and a Button that is also the trigger of a
// tooltip and a menu.
import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

void main() {
  testClient(
    "a toast's action and close are pressed by their text, a link action too",
    (tester) async {
      final registry = ObservationRegistry();
      final toaster = Toaster();
      final undone = <String>[];
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: SdkToastRegion(
            id: 'toasts',
            toaster: toaster,
            closeLabel: 'Dismiss',
          ),
        ),
      );
      // Shows a toast, presses one of its buttons by text, and lets it go.
      Future<AgentComponent?> pressed(
        String title,
        String text, [
        String? href,
      ]) async {
        toaster.show(
          title,
          persistent: true,
          action: ToastAction('Undo', href: href, run: () => undone.add(title)),
        );
        await pumpEventQueue();
        final seen = registry
            .snapshot()
            .where((found) => found.component == 'toast')
            .firstOrNull;
        final outcome = await registry.act([
          AgentStep(seen!.ref, 'press', [text]),
        ]);
        expect(outcome.status, AgentStatus.completed, reason: outcome.message);
        await pumpEventQueue();
        return seen;
      }

      final deleted = await pressed('Deleted', 'Undo');
      expect(deleted!.buttons, ['Undo', 'Dismiss']);
      expect(deleted.actions, containsAll(['pause', 'press']));
      final archived = await pressed('Archived', 'Undo', '#archive');
      expect(archived!.buttons, ['Undo', 'Dismiss']);
      expect(undone, ['Deleted', 'Archived']);
      await pressed('Saved', 'Dismiss');
      expect(undone, ['Deleted', 'Archived']);
      expect(toaster.entries, isEmpty);
    },
  );

  // Upstream observes the toast region as one component (definePrimitive
  // name "toast", agent.actions ['pause']) whose buttons are every visible
  // toast's; a press whose text names two of them is refused, not guessed
  // (agent.ts pressing: '"X" names N buttons in ref. Use the whole text of one.').
  testClient(
    'two toasts with the same button text refuse a press by that text',
    (tester) async {
      final registry = ObservationRegistry();
      final toaster = Toaster();
      final undone = <String>[];
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: SdkToastRegion(
            id: 'toasts',
            toaster: toaster,
            closeLabel: 'Dismiss',
          ),
        ),
      );
      for (final title in ['Saved', 'Deleted']) {
        toaster.show(
          title,
          persistent: true,
          action: ToastAction('Undo', run: () => undone.add(title)),
        );
      }
      await pumpEventQueue();
      final toasts = registry
          .snapshot()
          .where((found) => found.component == 'toast' && !found.offPage)
          .toList();
      expect(toasts, hasLength(1));
      expect(toasts.single.buttons, ['Undo', 'Dismiss', 'Undo', 'Dismiss']);
      final outcome = await registry.act([
        AgentStep(toasts.single.ref, 'press', ['Undo']),
      ]);
      expect(outcome.status, isNot(AgentStatus.completed));
      expect(outcome.message, contains('names 2 buttons'));
      expect(undone, isEmpty);
      expect(toaster.entries, hasLength(2));
    },
  );

  testClient("a toolbar's buttons are pressed by their text", (tester) async {
    final registry = ObservationRegistry();
    final pressed = <String>[];
    final toolbar = ToolbarController([
      for (final text in ['Bold', 'Italic'])
        ToolbarItem.button(text, text, onActivate: () => pressed.add(text)),
    ]);
    tester.pumpComponent(
      SdkObservationScope(
        registry: registry,
        child: SdkToolbar(id: 'format', label: 'Format', controller: toolbar),
      ),
    );
    await pumpEventQueue();
    final component = registry
        .snapshot()
        .where((found) => found.label == 'Format')
        .single;
    expect(component.buttons, ['Bold', 'Italic']);
    expect(component.actions, ['press']);
    final outcome = await registry.act([
      AgentStep('Format', 'press', ['Italic']),
    ]);
    expect(outcome.status, AgentStatus.completed, reason: outcome.message);
    expect(pressed, ['Italic']);
  });

  testClient(
    'a press by label on a Button that opens a tooltip and a menu presses the Button',
    (tester) async {
      final registry = ObservationRegistry();
      var clicked = 0;
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: div([
            SdkButton(
              attributes: const {'id': 'account', 'aria-label': 'Account'},
              action: () => clicked++,
              builder: (_) => .text('A'),
            ),
            SdkTooltip<void>(
              id: 'account-hint',
              trigger: '',
              message: 'Account',
              externalTrigger: 'account',
              controller: TooltipController<void>(),
            ),
            SdkMenu(
              id: 'account-menu',
              label: 'Account',
              externalTrigger: 'account',
              controller: SdkMenuController([MenuEntry('out', 'Sign out')]),
            ),
          ]),
        ),
      );
      await pumpEventQueue();
      final outcome = await registry.act([AgentStep('Account', 'press')]);
      expect(outcome.status, AgentStatus.completed, reason: outcome.message);
      expect(clicked, 1);
    },
  );

  testClient(
    'the snapshot leaves out a closed tooltip whose trigger is a listed Button',
    (tester) async {
      final registry = ObservationRegistry();
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: div([
            SdkButton(
              attributes: const {'id': 'account', 'aria-label': 'Account'},
              action: () {},
              builder: (_) => .text('A'),
            ),
            SdkTooltip<void>(
              id: 'account-hint',
              trigger: '',
              message: 'Account',
              externalTrigger: 'account',
              controller: TooltipController<void>(),
            ),
            SdkTooltip<void>(
              id: 'help-hint',
              trigger: 'Help',
              message: 'Help',
              controller: TooltipController<void>(),
            ),
          ]),
        ),
      );
      await pumpEventQueue();
      expect(
        [
          for (final component in registry.snapshot())
            if (!component.offPage) [component.component, component.label],
        ],
        [
          ['button', 'Account'],
          ['tooltip', 'Help'],
        ],
      );
    },
  );
}
