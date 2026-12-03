import 'dart:async';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets(
    'modified Enter runs a matching shortcut or falls back to the highlighted command',
    (tester) async {
      final heard = <String>[];
      final actions = <ActionDetails>[];
      final registry = SdkShortcutRegistry();
      registry.register(
        ShortcutBinding('ctrl+shift+enter', () => heard.add('submit')),
      );
      registry.register(
        ShortcutBinding(
          'alt+enter',
          () => heard.add('blocked'),
          allowInInput: false,
        ),
      );
      final c = CommandController(
        const [
          CommandItem('copy', 'Copy'),
          CommandItem('save', 'Save', shortcut: 'ctrl+enter'),
        ],
        onAction: heard.add,
        onActionWithDetails: (_, details) => actions.add(details),
      );
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          builder: (_, _) => SdkShortcutHost(
            registry: registry,
            child: SdkCommand(label: 'Command', controller: c),
          ),
        ),
      );
      await tester.showKeyboard(find.byType(EditableText));
      for (final modifiers in [
        [LogicalKeyboardKey.controlLeft],
        [LogicalKeyboardKey.controlLeft, LogicalKeyboardKey.shiftLeft],
        [LogicalKeyboardKey.altLeft],
        <LogicalKeyboardKey>[],
      ]) {
        for (final key in modifiers) {
          await tester.sendKeyDownEvent(key);
        }
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        for (final key in modifiers.reversed) {
          await tester.sendKeyUpEvent(key);
        }
        await tester.pump();
      }
      expect(heard, ['save', 'submit', 'copy', 'copy']);
      expect(actions.map((a) => (a.input.control, a.input.alt)), [
        (true, false),
        (false, true),
        (false, false),
      ]);
      expect(actions.map((a) => a.source), everyElement(ChangeSource.keyboard));
      expect(actions.map((a) => a.input.event), everyElement(isA<KeyEvent>()));
      await tester.tap(find.text('Copy'));
      await tester.pump();
      expect(actions.last.source, ChangeSource.touch);
      expect(actions.last.input.event, isA<TapUpDetails>());
      await tester.pumpWidget(const SizedBox());
      c.dispose();
    },
  );

  testWidgets('command shortcuts follow mounted data and controller changes', (
    tester,
  ) async {
    final calls = <String>[];
    final reasons = <CommandReason>[];
    final command = CommandController([
      CommandItem(
        'tools',
        'Tools',
        children: [
          CommandItem(
            'log',
            'View log',
            shortcut: 'ctrl+k',
            onSelect: (change) => reasons.add(change.reason),
          ),
        ],
      ),
    ], onAction: calls.add);
    Future<void> mount(CommandController controller) => tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        builder: (_, _) =>
            SdkCommand(label: 'Commands', controller: controller),
      ),
    );
    Future<void> chord() async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    }

    await mount(command);
    await tester.showKeyboard(find.byType(EditableText));
    await chord();
    expect(calls, ['log']);
    expect(reasons, [CommandReason.shortcut]);
    command.replaceItems(const [CommandItem('new', 'New', shortcut: 'j')]);
    await tester.pump();
    await chord();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyJ);
    expect(calls, ['log']);
    FocusManager.instance.primaryFocus!.unfocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyJ);
    final replacement = CommandController(const [
      CommandItem('run', 'Run', shortcut: 'ctrl+k'),
    ], onAction: calls.add);
    await mount(replacement);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyJ);
    await chord();
    await tester.pumpWidget(const SizedBox());
    await chord();
    expect(calls, ['log', 'new', 'run']);
    command.dispose();
    replacement.dispose();
  });

  testWidgets('command editor pages its highlight while retaining focus', (
    tester,
  ) async {
    final reasons = <CommandReason>[];
    final command = CommandController([
      for (var i = 0; i < 13; i++) CommandItem('$i', 'Item $i'),
    ], onValueChange: (event) => reasons.add(event.reason));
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
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer();
    await mouse.moveTo(tester.getCenter(find.text('Item 2')));
    await tester.pump();
    expect(command.active, '2');
    expect(reasons.last, CommandReason.hover);
    await mouse.removePointer();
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
