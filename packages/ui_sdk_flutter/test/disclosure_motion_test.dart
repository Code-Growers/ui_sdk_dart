import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets(
    'accordion names come from triggers and locked sections stay open',
    (tester) async {
      final registry = ObservationRegistry();
      final sections = AccordionController(
        ['a', 'b', 'c'],
        multiple: true,
        initial: ['c'],
      );
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SdkObservationScope(
            registry: registry,
            child: SdkAccordion(
              observationLabel: 'Help',
              controller: sections,
              triggerDisabled: (value) => value == 'c',
              triggerBuilder: (value, _) => Text(
                const {'a': 'Billing', 'b': 'Returns', 'c': 'Staff'}[value]!,
              ),
              panelBuilder: (value) => Text('Panel for $value'),
            ),
          ),
        ),
      );
      Future<AgentStatus> act(
        String name, [
        List<Object?> args = const [],
      ]) async => (await registry.act([AgentStep('Help', name, args)])).status;
      final items = registry.query(within: 'Help').single.items;
      expect(items.map((item) => item.label), ['Billing', 'Returns', 'Staff']);
      expect(items.last.disabled, isTrue);
      expect(
        await act('setValue', [
          ['c', 'Billing', 'Missing'],
        ]),
        AgentStatus.refused,
      );
      expect(sections.value, ['c']);
      expect(await act('open', ['Billing']), AgentStatus.completed);
      expect(
        await act('setValue', [
          ['Staff', 'Returns'],
        ]),
        AgentStatus.completed,
      );
      expect(sections.value, ['c', 'b']);
      expect(await act('close', ['Staff']), AgentStatus.refused);
      expect(await act('closeAll'), AgentStatus.completed);
      expect(sections.value, ['c']);
      expect(await act('openAll'), AgentStatus.completed);
      expect(sections.value, ['c', 'a', 'b']);
    },
  );

  testWidgets('a closing collapsible folds from the updated child height', (
    tester,
  ) async {
    Widget view(bool open, double height) => Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: SdkCollapsible(
          expanded: open,
          duration: const Duration(milliseconds: 200),
          trigger: const Text('Details'),
          content: SizedBox(height: height, width: 40),
        ),
      ),
    );
    await tester.pumpWidget(view(true, 56));
    final panel = find.byType(SizeTransition);
    expect(tester.getSize(panel).height, 56);
    await tester.pumpWidget(view(false, 84));
    expect(tester.getSize(panel).height, 84);
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.getSize(panel).height, closeTo(42, 1));
    await tester.pumpAndSettle();
    expect(panel, findsNothing);
  });
  testWidgets('accordion exit can reverse without a stale completion', (
    tester,
  ) async {
    final settled = <bool>[];
    final c = AccordionController(['a'], initial: ['a']);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: SdkAccordion(
          controller: c,
          duration: const Duration(milliseconds: 200),
          onItemChangeComplete: (_, open) => settled.add(open),
          triggerBuilder: (_, __) => const Text('Title'),
          panelBuilder: (_) => const Text('Body'),
        ),
      ),
    );
    c.close('a');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    expect(find.text('Body'), findsOneWidget);
    c.open('a');
    await tester.pumpAndSettle();
    expect(settled, [true]);
    c.close('a');
    await tester.pumpAndSettle();
    expect(settled, [true, false]);
    expect(find.text('Body'), findsNothing);
  });
}
