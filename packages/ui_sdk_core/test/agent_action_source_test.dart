import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Upstream react/test/agent-action-source.test.tsx, through the core
/// controllers both renderers bind for agents.
void main() {
  test(
    "a menu item's onSelect and the menu's onAction hear that an agent chose it",
    () async {
      final sources = <ChangeSource>[];
      final registry = ObservationRegistry();
      final c = SdkMenuController([
        MenuEntry(
          'archive',
          'Archive',
          onSelect: (selection) => sources.add(selection.source),
        ),
      ], onActionWithDetails: (_, details) => sources.add(details.source));
      addTearDown(c.dispose);
      c.bindObservation(
        ValueObservationBinding<bool>(),
        registry,
        label: 'Actions',
      );
      final result = await registry.act([
        AgentStep('Actions', 'press', ['Archive']),
      ]);
      expect(result.status, AgentStatus.completed);
      expect(sources, [ChangeSource.agent, ChangeSource.agent]);
    },
  );

  test(
    "a command's onSelect and the command's onAction hear that an agent ran it",
    () async {
      final sources = <ChangeSource>[];
      final registry = ObservationRegistry();
      final c = CommandController([
        CommandItem(
          'calendar',
          'Calendar',
          onSelect: (selection) => sources.add(selection.source),
        ),
      ], onActionWithDetails: (_, details) => sources.add(details.source));
      addTearDown(c.dispose);
      c.bindObservation(
        ValueObservationBinding<String?>(),
        registry,
        label: 'Search commands',
      );
      final result = await registry.act([
        AgentStep('Search commands', 'run', ['calendar']),
      ]);
      expect(result.status, AgentStatus.completed);
      expect(sources, [ChangeSource.agent, ChangeSource.agent]);
    },
  );
}
