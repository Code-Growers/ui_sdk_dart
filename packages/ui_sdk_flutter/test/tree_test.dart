import 'dart:async';
import 'dart:ui' show SemanticsAction;

import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('typeahead and announcements read the custom tree label', (
    tester,
  ) async {
    final tree = TreeController([
      TreeItem('a', 'One'),
      TreeItem('b', 'Two', children: [TreeItem('c', 'Three')]),
    ], checkable: true);
    final heard = <String>[];
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        builder: (_, _) => Center(
          child: SdkTree(
            controller: tree,
            label: 'Files',
            rowBuilder: (item, _) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const ExcludeSemantics(child: Text('Badge')),
                Text(item.value == 'b' ? 'Reports' : item.label),
              ],
            ),
            announcement: (event) {
              heard.add(event.label);
              return event.defaultText;
            },
          ),
        ),
      ),
    );
    Focus.of(tester.element(find.text('One'))).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyR, character: 'r');
    await tester.pump();
    expect(tree.active, 'b');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(heard, ['Reports']);
    await tester.pump(const Duration(milliseconds: 110));
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets(
    'virtual tree typeahead can find an unmounted row by its model label',
    (tester) async {
      final tree = TreeController([
        for (var i = 0; i < 80; i++)
          TreeItem('$i', i == 79 ? 'Zebra' : 'Item $i'),
      ]);
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          builder: (_, _) => Center(
            child: SdkTree(
              controller: tree,
              label: 'Files',
              viewportExtent: 100,
              rowBuilder: (item, _) => Text('Rendered ${item.value}'),
            ),
          ),
        ),
      );
      expect(find.text('Rendered 79'), findsNothing);
      await tester.tap(find.text('Rendered 0'));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ, character: 'z');
      await tester.pumpAndSettle();
      expect(tree.active, '79');
      expect(find.text('Rendered 79').hitTestable(), findsOneWidget);
    },
  );

  testWidgets(
    'row actions report pointer, keyboard, and semantics activation',
    (tester) async {
      final actions = <ActionDetails>[];
      final tree = TreeController([
        TreeItem('a', 'Row'),
      ], onActionWithDetails: (_, details) => actions.add(details));
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          builder: (_, _) => SdkTree(label: 'Files', controller: tree),
        ),
      );
      final row = find.text('Row');
      await tester.tap(row);
      await tester.pump();
      expect(actions.single.source, ChangeSource.touch);
      expect(actions.single.input.event, isA<TapUpDetails>());
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      expect(actions.last.source, ChangeSource.keyboard);
      expect(actions.last.input.shift, isTrue);
      expect(actions.last.input.event, isA<KeyEvent>());
      final node = tester.getSemantics(find.bySemanticsLabel('Row'));
      node.owner!.performAction(node.id, SemanticsAction.tap);
      await tester.pump();
      expect(actions.last.source, ChangeSource.virtual);
      expect(actions.last.input.event, isNull);
      expect(actions, hasLength(3));
    },
  );

  testWidgets(
    'tree discovery includes mounted rows and searches into collapsed folders',
    (tester) async {
      final registry = ObservationRegistry(),
          tree = TreeController(treeFromPaths(['folder/file']));
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          builder: (_, _) => SdkObservationScope(
            registry: registry,
            child: Center(
              child: SdkTree(
                label: 'Files',
                controller: tree,
                keepMounted: true,
              ),
            ),
          ),
        ),
      );
      expect(registry.snapshot().single.items.map((row) => row.label), [
        'folder',
      ]);
      expect(
        registry.query(within: 'Files', text: 'file').single.items.single.value,
        'folder/file',
      );
      tree.expand('folder');
      await tester.pumpAndSettle();
      expect(registry.snapshot().single.items.map((row) => row.label), [
        'folder',
        'file',
      ]);
    },
  );

  testWidgets(
    'a focused branch announces accepted disclosure changes on Apple platforms',
    (tester) async {
      final tree = TreeController(treeFromPaths(['folder/file']));
      final messages = <String>[];
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          builder: (_, _) => Center(
            child: SdkTree(
              label: 'Files',
              controller: tree,
              announcement: (event) {
                messages.add(event.defaultText);
                return '${event.label}: ${event.defaultText}';
              },
            ),
          ),
        ),
      );
      tree.expand('folder');
      tree.collapse('folder');
      expect(messages, isEmpty);
      Focus.of(tester.element(find.text('folder'))).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump(const Duration(milliseconds: 110));
      final apple = defaultTargetPlatform == TargetPlatform.macOS;
      expect(messages, apple ? ['Expanded'] : isEmpty);
      if (apple) {
        expect(find.bySemanticsLabel('folder: Expanded'), findsOneWidget);
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      expect(messages, apple ? ['Expanded', 'Collapsed'] : isEmpty);
    },
    variant: TargetPlatformVariant({
      TargetPlatform.macOS,
      TargetPlatform.android,
    }),
  );

  testWidgets(
    'reveal scrolls a virtual row into view and gives its tree keyboard focus',
    (tester) async {
      final tree = TreeController(
        treeFromPaths([for (var i = 0; i < 80; i++) 'folder/row$i']),
      );
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          builder: (_, _) => Center(
            child: SdkTree(
              label: 'Files',
              controller: tree,
              viewportExtent: 100,
            ),
          ),
        ),
      );
      expect(find.text('row79'), findsNothing);
      tree.reveal('folder/row79');
      await tester.pumpAndSettle();
      expect(find.text('row79').hitTestable(), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      expect(tree.active, 'folder/row78');
      expect(tree.selected, isEmpty);
    },
  );

  testWidgets('an agent asks before it takes out a row with `confirm`', (
    tester,
  ) async {
    final tree = TreeController([
      TreeItem('x', 'X'),
      TreeItem('keys', 'Keys', confirm: 'Drops the keys'),
    ], mode: TreeMode.multiple)..setSelected(['keys']);
    final registry = ObservationRegistry();
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        builder: (_, _) => SdkObservationScope(
          registry: registry,
          child: SdkTree(label: 'Files', controller: tree),
        ),
      ),
    );
    final result = await registry.act([
      AgentStep('Files', 'setValue', [
        ['x'],
      ]),
    ]);
    expect(result.status, AgentStatus.confirmationRequired);
    expect(tree.selected, ['keys']);
  });

  testWidgets('`allow` gets the value of a row an agent names by its label', (
    tester,
  ) async {
    final tree = TreeController([
      TreeItem('a', 'One'),
      TreeItem('b', 'Same'),
      TreeItem('c', 'Same'),
    ], mode: TreeMode.multiple);
    final registry = ObservationRegistry();
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        builder: (_, _) => SdkObservationScope(
          registry: registry,
          child: SdkTree(label: 'Files', controller: tree),
        ),
      ),
    );
    final asked = <Object?>[];
    Future<AgentStatus> select(String label) async => (await registry.act(
      [
        AgentStep('Files', 'setSelected', [
          [label],
        ]),
      ],
      allow: (_, step) {
        asked.add(step.arguments.single);
        return true;
      },
    )).status;
    expect(await select('Same'), AgentStatus.refused);
    expect(await select('One'), AgentStatus.completed);
    expect(asked, [
      ['a'],
    ]);
    expect(tree.selected, ['a']);
  });

  testWidgets(
    'a disabled field set blocks tree focus, activation and observed actions',
    (tester) async {
      final tree = TreeController(
        treeFromPaths(['a/one', 'b/two']),
        automatic: true,
      );
      final registry = ObservationRegistry();
      Future<AgentStatus> expand() async => (await registry.act([
        AgentStep('Files', 'expand', ['a']),
      ])).status;
      Future<void> render(bool disabled) => tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          builder: (_, _) => SdkObservationScope(
            registry: registry,
            child: Center(
              child: SdkFieldSet(
                disabled: disabled,
                legend: 'Group',
                children: [SdkTree(label: 'Files', controller: tree)],
              ),
            ),
          ),
        ),
      );
      await render(true);
      Focus.of(tester.element(find.text('a'))).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.tap(find.text('b'), warnIfMissed: false);
      expect(tree.active, 'a');
      expect(await expand(), AgentStatus.unavailable);
      expect(tree.selected, isEmpty);
      expect(tree.expanded, isEmpty);
      await render(false);
      expect(await expand(), AgentStatus.completed);
      tree.collapse('a');
      await tester.pumpAndSettle();
      await tester.tap(find.text('b'));
      await tester.pumpAndSettle();
      expect(tree.selected, ['b']);
      expect(tree.expanded, ['b']);
    },
  );

  testWidgets(
    'a nested group can override the default that retains closed rows',
    (tester) async {
      final tree = TreeController(treeFromPaths(['a/one', 'b/two']));
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          builder: (_, _) => Center(
            child: SdkTree(
              label: 'Files',
              controller: tree,
              keepMounted: true,
              keepGroupMounted: (value) => value == 'b' ? false : null,
            ),
          ),
        ),
      );
      final retained = find.text('one', skipOffstage: false);
      final original = tester.element(retained);
      expect(find.text('two', skipOffstage: false), findsNothing);
      tree.setExpanded(['a', 'b']);
      await tester.pumpAndSettle();
      expect(tester.element(find.text('one')), original);
      expect(find.text('two'), findsOneWidget);
      tree.setExpanded([]);
      await tester.pumpAndSettle();
      expect(tester.element(retained), original);
      expect(find.text('two', skipOffstage: false), findsNothing);
    },
  );

  testWidgets(
    'a second forward arrow selects the first lazy child when it arrives',
    (tester) async {
      final result = Completer<List<TreeItem>>();
      late TreeLoadRequest pending;
      final tree = TreeController(
        [TreeItem('r', 'Remote', children: [])],
        automatic: true,
        loadChildren: (_, request) {
          pending = request;
          return result.future;
        },
      );
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          builder: (_, _) => Center(
            child: SdkTree(label: 'Files', controller: tree),
          ),
        ),
      );
      Focus.of(tester.element(find.text('Remote'))).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      expect(pending.cancelled, false);
      result.complete([TreeItem('child', 'Child')]);
      await tester.pumpAndSettle();
      expect(tree.active, 'child');
      expect(tree.selected, ['child']);
      expect(find.text('Child'), findsOneWidget);
    },
  );
  testWidgets(
    'Option with an indicator or logical arrow changes the whole subtree',
    (tester) async {
      final tree = TreeController(
        treeFromPaths(['src/widgets/text', 'docs/page']),
      );
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          builder: (_, _) => Directionality(
            textDirection: TextDirection.rtl,
            child: Center(
              child: SdkTree(label: 'Files', controller: tree),
            ),
          ),
        ),
      );
      await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
      await tester.tap(find.text('▸').first);
      await tester.pumpAndSettle();
      expect(tree.expanded, ['src', 'src/widgets']);
      expect(find.text('text'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(tree.expanded, isEmpty);
      expect(tree.active, 'src');
      await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    },
  );

  testWidgets(
    'a nested branch reverses its collapse while keeping its child mounted',
    (tester) async {
      final tree = TreeController(
        treeFromPaths(['src/widget']),
        expanded: ['src'],
      );
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          builder: (_, _) => Center(
            child: SdkTree(
              label: 'Files',
              controller: tree,
              duration: const Duration(milliseconds: 200),
            ),
          ),
        ),
      );
      final child = find.text('widget');
      final original = tester.element(child);
      final transition = find
          .ancestor(of: child, matching: find.byType(SizeTransition))
          .first;
      final height = tester.getSize(transition).height;
      tree.setExpanded([]);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.getSize(transition).height, closeTo(height / 2, 1));
      expect(tester.element(child), original);
      tree.revealBranch('src');
      await tester.pumpAndSettle();
      expect(tester.element(child), original);
      expect(tester.getSize(transition).height, height);
      tree.setExpanded([]);
      await tester.pumpAndSettle();
      expect(child, findsNothing);
    },
  );
  testWidgets('virtual tree moves its window to the keyboard target', (
    tester,
  ) async {
    final tree = TreeController([
      for (var i = 0; i < 150; i++) TreeItem('f$i', 'File $i'),
    ]);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, __, ___) => Center(
            child: SdkTree(
              label: 'Files',
              controller: tree,
              viewportExtent: 100,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('File 149'), findsNothing);
    await tester.tap(find.text('File 0'));
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pumpAndSettle();
    expect(tree.active, 'f149');
    expect(find.text('File 149').hitTestable(), findsOneWidget);
  });
  testWidgets(
    'keyboard navigates expanded rows and restores focus on collapse',
    (tester) async {
      final tree = TreeController([
        TreeItem('p', 'Parent', children: [TreeItem('c', 'Child')]),
      ], checkable: true);
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, __, ___) => Center(
              child: SdkTree(label: 'Files', controller: tree),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Parent'));
      await tester.pump();
      expect(find.text('Child'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(tree.checked, ['c']);
      tree.setExpanded([]);
      await tester.pump();
      expect(tree.active, 'p');
      expect(find.text('Child'), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(find.text('Child'), findsOneWidget);
    },
  );
}
