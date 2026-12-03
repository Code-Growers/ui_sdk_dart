import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('command editor pages its highlight while retaining focus', (
    tester,
  ) async {
    final command = CommandController([
      for (var i = 0; i < 13; i++) CommandItem('$i', 'Item $i'),
    ]);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        builder: (_, _) => SingleChildScrollView(
          child: SdkCommand(label: 'Commands', controller: command),
        ),
      ),
    );
    await tester.tap(find.byType(EditableText));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    expect(command.active, '10');
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    expect(command.active, '0');
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus,
      isTrue,
    );
  });

  testWidgets('an observed command runs only while its result is shown', (
    tester,
  ) async {
    final registry = ObservationRegistry();
    final selected = <String>[];
    final command = CommandController(const [
      CommandItem('new', 'New file'),
      CommandItem('save', 'Save file'),
    ], onAction: selected.add);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        builder: (_, _) => SdkObservationScope(
          registry: registry,
          child: SdkCommand(label: 'Tools', controller: command),
        ),
      ),
    );
    final step = AgentStep('Tools', 'run', ['NEW FILE']);
    expect((await registry.act([step])).status, AgentStatus.completed);
    command.search('save');
    expect((await registry.act([step])).status, AgentStatus.refused);
    expect(selected, ['new']);
  });

  testWidgets('a visible empty message owns the live region during search', (
    tester,
  ) async {
    final c = CommandController(const [CommandItem('new', 'New file')]);
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        builder: (_, _) => SdkCommand(
          controller: c,
          label: 'Commands',
          emptyLabel: 'No commands found',
          announcement: (_) => 'Count announcement',
        ),
      ),
    );
    c.search('zzz');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    final live = tester.widgetList<Semantics>(
      find.ancestor(
        of: find.text('No commands found'),
        matching: find.byType(Semantics),
      ),
    );
    expect(live.any((entry) => entry.properties.liveRegion == true), isTrue);
    expect(find.bySemanticsLabel('Count announcement'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    c.dispose();
    semantics.dispose();
  });

  testWidgets('IME commit schedules the localized results announcement', (
    tester,
  ) async {
    final c = CommandController(const [
      CommandItem('build', 'Build'),
      CommandItem('test', 'Test'),
    ]);
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        builder: (_, __) => SdkCommand(
          label: 'Search commands',
          controller: c,
          announcement: (results) =>
              'Matches for ${results.query}: ${results.count}',
        ),
      ),
    );
    await tester.showKeyboard(find.byType(EditableText));
    const composing = TextEditingValue(
      text: 'bui',
      selection: TextSelection.collapsed(offset: 3),
      composing: TextRange(start: 0, end: 3),
    );
    tester.testTextInput.updateEditingValue(composing);
    await tester.pump();
    expect(c.query, 'bui');
    expect(c.filterQuery, isEmpty);
    expect(c.results, hasLength(2));
    tester.testTextInput.updateEditingValue(
      composing.copyWith(composing: TextRange.empty),
    );
    await tester.pump();
    expect(c.query, 'bui');
    expect(find.bySemanticsLabel('Matches for bui: 1'), findsNothing);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.bySemanticsLabel('Matches for bui: 1'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    c.dispose();
    semantics.dispose();
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('pending action announces once its first second elapses', (
    tester,
  ) async {
    final task = Completer<void>();
    final c = CommandController(const [
      CommandItem('run', 'Run'),
    ], onAction: (_) => task.future);
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        builder: (_, __) => SdkCommand(
          label: 'Commands',
          controller: c,
          pendingAnnouncement: 'Running command',
          optionBuilder: (option, _, __) => Text(option.label.toUpperCase()),
        ),
      ),
    );
    await tester.tap(find.text('RUN'));
    await tester.pump(const Duration(milliseconds: 900));
    expect(find.bySemanticsLabel('Running command'), findsNothing);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.bySemanticsLabel('Running command'), findsOneWidget);
    task.complete();
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Running command'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    c.dispose();
    semantics.dispose();
  });

  testWidgets('typing and Enter run commands on a nested page', (tester) async {
    String? chosen;
    final c = CommandController(
      const [
        CommandItem(
          'build',
          'Build',
          children: [CommandItem('log', 'Show log')],
        ),
      ],
      onAction: (id) {
        chosen = id;
      },
    );
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        builder: (_, __) => Center(
          child: SdkCommand(label: 'Search commands', controller: c),
        ),
      ),
    );
    await tester.enterText(find.byType(EditableText), 'bui');
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(c.pages, ['build']);
    await tester.enterText(find.byType(EditableText), 'sl');
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(chosen, 'log');
  });
}
