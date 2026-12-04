import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets(
    'removing a toolbar sharing a controller preserves the surviving editor and its focus',
    (tester) async {
      final toolbar = ToolbarController([]);
      Widget layout({required bool first}) => Directionality(
        textDirection: TextDirection.ltr,
        child: Column(
          children: [
            if (first)
              SdkToolbar(
                key: const ValueKey('first'),
                controller: toolbar,
                label: 'First',
                child: const SdkToolbarMember(
                  item: ToolbarItem.button('a', 'First'),
                ),
              ),
            SdkToolbar(
              key: const ValueKey('second'),
              controller: toolbar,
              label: 'Second',
              child: const SdkToolbarMember(
                item: ToolbarItem.input('b', 'Editor'),
              ),
            ),
          ],
        ),
      );
      await tester.pumpWidget(layout(first: true));
      await tester.pumpAndSettle();
      toolbar.focus('b');
      await tester.pump();
      await tester.enterText(find.byType(EditableText), 'keep');
      final before = tester.widget<EditableText>(find.byType(EditableText));
      await tester.pumpWidget(layout(first: false));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final after = tester.widget<EditableText>(find.byType(EditableText));
      expect(after.focusNode, same(before.focusNode));
      expect(after.focusNode.hasPrimaryFocus, isTrue);
      expect(after.controller.text, 'keep');
      expect(toolbar.items.map((item) => item.value), ['b']);
    },
  );

  testWidgets(
    'a custom separator follows the toolbar orientation and is skipped during navigation',
    (tester) async {
      for (final vertical in [false, true]) {
        final toolbar = ToolbarController([], vertical: vertical);
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: SdkToolbar(
              label: 'Tools',
              controller: toolbar,
              child: Row(
                children: [
                  const SdkToolbarMember(
                    item: ToolbarItem.button('a', 'First'),
                  ),
                  SdkToolbarSeparator(
                    label: 'Divider',
                    builder: (state) => Text(state.orientation.name),
                  ),
                  const SdkToolbarMember(item: ToolbarItem.button('b', 'Next')),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text(vertical ? 'horizontal' : 'vertical'), findsOneWidget);
        expect(find.bySemanticsLabel('Divider'), findsOneWidget);
        toolbar.focus('a');
        await tester.pump();
        await tester.sendKeyEvent(
          vertical
              ? LogicalKeyboardKey.arrowDown
              : LogicalKeyboardKey.arrowRight,
        );
        await tester.pump();
        expect(toolbar.active, 'b');
      }
    },
  );
  testWidgets(
    'a custom focusable toolbar button keeps one action and participates in traversal',
    (tester) async {
      final toolbar = ToolbarController([]);
      var calls = 0;
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => SdkToolbar(
              label: 'Tools',
              controller: toolbar,
              child: Row(
                children: [
                  SdkToolbarMember(
                    item: ToolbarItem.button(
                      'a',
                      'Custom',
                      onActivate: () => calls++,
                    ),
                    actionBuilder: (node, activate) => FocusableActionDetector(
                      key: const ValueKey('custom-button'),
                      focusNode: node,
                      actions: {
                        ActivateIntent: CallbackAction<ActivateIntent>(
                          onInvoke: (_) {
                            activate?.call();
                            return null;
                          },
                        ),
                      },
                      child: GestureDetector(
                        onTap: activate,
                        child: const Text('Run'),
                      ),
                    ),
                  ),
                  const SdkToolbarMember(
                    item: ToolbarItem.link(
                      'x',
                      'Locked',
                      href: '#x',
                      disabled: true,
                      focusableWhenDisabled: false,
                    ),
                  ),
                  const SdkToolbarMember(item: ToolbarItem.button('b', 'Next')),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      toolbar.focus('a');
      await tester.pump();
      final button = tester.widget<FocusableActionDetector>(
        find.byKey(const ValueKey('custom-button')),
      );
      expect(button.focusNode!.hasPrimaryFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(calls, 1);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(toolbar.active, 'b');
      expect(button.focusNode!.skipTraversal, isTrue);
      await tester.tap(find.text('Run'));
      await tester.pump();
      expect(calls, 2);
      expect(toolbar.active, 'a');
    },
  );

  testWidgets(
    'composed toggles share the toolbar tab stop and arrow keys while the group keeps selection',
    (tester) async {
      final toolbar = ToolbarController([]);
      final align = ToggleGroupController([]);
      final showGroup = ValueNotifier(true);
      final wrapped = <bool>[];
      final nodes = <String, FocusNode>{};
      Widget toggle(String key, {bool disabled = false, String? value}) =>
          SdkToggle(
            key: ValueKey(key),
            value: value,
            label: key,
            disabled: disabled ? true : null,
            onChanged: value == null ? wrapped.add : null,
            child: Builder(
              builder: (context) {
                nodes[key] = Focus.of(context);
                return Text(key);
              },
            ),
          );
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => Center(
              child: SdkToolbar(
                label: 'Format',
                controller: toolbar,
                child: ValueListenableBuilder<bool>(
                  valueListenable: showGroup,
                  builder: (_, show, _) => Row(
                    children: [
                      const SdkToolbarMember(
                        item: ToolbarItem.button('cut', 'Cut'),
                      ),
                      if (show)
                        SdkPrimitive(
                          definition: toggleGroupPrimitive,
                          options: ToggleGroupOptions(controller: align),
                          builder: (_) => SdkPrimitivePart(
                            slot: 'group',
                            builder: (_) => Row(
                              children: [
                                toggle('left', value: 'left'),
                                toggle(
                                  'center',
                                  value: 'center',
                                  disabled: true,
                                ),
                                toggle('right', value: 'right'),
                              ],
                            ),
                          ),
                        ),
                      toggle('wrap'),
                      const SdkToolbarMember(
                        item: ToolbarItem.button('more', 'More'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      String? focused() =>
          nodes.entries
              .where((entry) => entry.value.hasPrimaryFocus)
              .firstOrNull
              ?.key ??
          toolbar.active;
      List<String> stops() => [
        for (final entry in nodes.entries)
          if (!entry.value.skipTraversal &&
              entry.value.context?.mounted == true)
            entry.key,
      ];

      expect(toolbar.items, hasLength(6));
      expect(toolbar.active, 'cut');
      expect(stops(), isEmpty);
      toolbar.focus('cut');
      await tester.pump();
      final visited = <String?>[];
      for (var i = 0; i < 6; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump();
        visited.add(focused());
      }
      expect(visited, ['left', 'center', 'right', 'wrap', 'more', 'cut']);
      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.pump();
      expect(toolbar.active, 'more');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(focused(), 'wrap');

      await tester.tap(find.text('right'));
      await tester.pumpAndSettle();
      expect(align.value, ['right']);
      expect(focused(), 'right');
      expect(stops(), ['right']);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(wrapped, [true]);
      expect(align.value, ['right']);
      expect(stops(), ['wrap']);
      await tester.tap(find.text('center'));
      await tester.pumpAndSettle();
      expect(align.value, ['right']);

      align.focus('left');
      await tester.pumpAndSettle();
      expect(focused(), 'left');
      expect(stops(), ['left']);

      showGroup.value = false;
      await tester.pumpAndSettle();
      expect(toolbar.items, hasLength(3));
      toolbar.focus('cut');
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(focused(), 'wrap');
      showGroup.value = true;
      await tester.pumpAndSettle();
      expect(toolbar.items, hasLength(6));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(focused(), 'right');
      expect(align.value, ['right']);
      await tester.pumpWidget(const SizedBox());
      expect(toolbar.items, isEmpty);
      expect(align.hasListeners, false);
      showGroup.dispose();
    },
  );

  testWidgets(
    'built-in toggle groups join a composed toolbar without sharing item values',
    (tester) async {
      final toolbar = ToolbarController([]);
      final format = ToggleGroupController(const [
        ToggleItem('bold', 'Bold'),
        ToggleItem('italic', 'Italic', disabled: true),
      ], multiple: true);
      final heading = ToggleGroupController(const [
        ToggleItem('bold', 'Heading'),
      ]);
      final showHeading = ValueNotifier(true);
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => Center(
              child: SdkToolbar(
                label: 'Edit',
                controller: toolbar,
                child: ValueListenableBuilder<bool>(
                  valueListenable: showHeading,
                  builder: (_, show, _) => Row(
                    children: [
                      const SdkToolbarMember(
                        item: ToolbarItem.button('undo', 'Undo'),
                      ),
                      SdkToggleGroup(label: 'Format', controller: format),
                      if (show)
                        SdkToggleGroup(label: 'Heading', controller: heading),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      FocusNode node(String text) => Focus.of(tester.element(find.text(text)));
      String? focused() => ['Bold', 'Italic', 'Heading']
          .where((text) => find.text(text).evaluate().isNotEmpty)
          .where((text) => node(text).hasPrimaryFocus)
          .firstOrNull;

      expect(toolbar.items, hasLength(4));
      expect(toolbar.active, 'undo');
      expect(node('Bold').skipTraversal, isTrue);
      toolbar.focus('undo');
      await tester.pump();
      final visited = <String?>[];
      for (var i = 0; i < 4; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump();
        visited.add(focused() ?? toolbar.active);
      }
      expect(visited, ['Bold', 'Italic', 'Heading', 'undo']);
      await tester.tap(find.text('Heading'));
      await tester.pumpAndSettle();
      expect(heading.value, ['bold']);
      expect(format.value, isEmpty);
      expect(node('Heading').skipTraversal, isFalse);
      expect(node('Bold').skipTraversal, isTrue);
      await tester.tap(find.text('Italic'));
      await tester.pumpAndSettle();
      expect(format.value, isEmpty);
      format.focus('bold');
      await tester.pumpAndSettle();
      expect(focused(), 'Bold');
      expect(node('Heading').skipTraversal, isTrue);
      showHeading.value = false;
      await tester.pumpAndSettle();
      expect(toolbar.items, hasLength(3));
      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.pump();
      expect(focused(), 'Italic');
      await tester.pumpWidget(const SizedBox());
      expect(toolbar.items, isEmpty);
      showHeading.dispose();
      format.dispose();
      heading.dispose();
    },
  );

  testWidgets(
    'a disabled composed toolbar group keeps members focusable and blocks their actions',
    (tester) async {
      final toolbar = ToolbarController([]);
      final disabled = ValueNotifier(true);
      var presses = 0;
      final pressed = <bool>[];
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => Center(
              child: SdkToolbar(
                label: 'Edit',
                controller: toolbar,
                child: ValueListenableBuilder<bool>(
                  valueListenable: disabled,
                  builder: (_, off, _) => Row(
                    children: [
                      const SdkToolbarMember(
                        item: ToolbarItem.button('a', 'Undo'),
                      ),
                      SdkToolbarGroup(
                        label: 'Format',
                        disabled: off,
                        child: Row(
                          children: [
                            SdkToolbarMember(
                              item: ToolbarItem.button(
                                'b',
                                'Bold',
                                onActivate: () => presses++,
                              ),
                            ),
                            SdkToggle(
                              label: 'Wrap',
                              onChanged: pressed.add,
                              child: const Text('Wrap'),
                            ),
                            const SdkToolbarGroup(
                              label: 'Nested',
                              child: SdkToolbarMember(
                                item: ToolbarItem.button(
                                  'c',
                                  'Clear',
                                  focusableWhenDisabled: false,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      FocusNode node(String text) => Focus.of(tester.element(find.text(text)));
      expect(
        tester.getSemantics(find.bySemanticsLabel('Format')),
        matchesSemantics(label: 'Format', hasEnabledState: true),
      );
      expect(toolbar.isDisabled('b'), isTrue);
      expect(toolbar.isDisabled('c'), isTrue);
      expect(toolbar.active, 'a');
      toolbar.focus('a');
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(toolbar.active, 'b');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(node('Wrap').hasPrimaryFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(toolbar.active, 'a');
      await tester.tap(find.text('Bold'));
      await tester.tap(find.text('Wrap'));
      await tester.pumpAndSettle();
      expect(presses, 0);
      expect(pressed, isEmpty);

      disabled.value = false;
      await tester.pumpAndSettle();
      expect(toolbar.isDisabled('b'), isFalse);
      await tester.tap(find.text('Bold'));
      await tester.tap(find.text('Wrap'));
      await tester.pumpAndSettle();
      expect(presses, 1);
      expect(pressed, [true]);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(toolbar.active, 'c');
      semantics.dispose();
      disabled.dispose();
    },
  );

  testWidgets(
    'independent toolbar members follow mounted order across keyed moves',
    (tester) async {
      final toolbar = ToolbarController([]);
      final order = ValueNotifier<List<String>>(['a', 'b', 'x']);
      final model = {
        'a': const ToolbarItem.button('a', 'First'),
        'b': const ToolbarItem.input('b', 'Filter', initial: 'edit'),
        'c': const ToolbarItem.link('c', 'More', href: '#more'),
        'x': const ToolbarItem.button(
          'x',
          'Locked',
          disabled: true,
          focusableWhenDisabled: false,
        ),
      };
      final children = {
        for (final entry in model.entries)
          entry.key: Padding(
            key: ValueKey(entry.key),
            padding: EdgeInsets.zero,
            child: SdkToolbarMember(item: entry.value),
          ),
      };
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => Center(
              child: SdkToolbar(
                label: 'Tools',
                controller: toolbar,
                child: ValueListenableBuilder<List<String>>(
                  valueListenable: order,
                  builder: (_, values, _) =>
                      Wrap(children: [for (final v in values) children[v]!]),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(toolbar.items.map((v) => v.value), ['a', 'b', 'x']);
      order.value = ['c', 'a', 'b', 'x'];
      await tester.pumpAndSettle();
      expect(toolbar.active, 'c');
      toolbar.focus('c');
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(toolbar.active, 'a');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      final editor = tester.widget<EditableText>(find.byType(EditableText));
      expect(editor.focusNode.hasPrimaryFocus, isTrue);
      expect(editor.controller.selection.extentOffset, 4);
      order.value = ['b', 'x', 'a', 'c'];
      await tester.pumpAndSettle();
      expect(toolbar.items.map((v) => v.value), ['b', 'x', 'a', 'c']);
      expect(editor.focusNode.hasPrimaryFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(toolbar.active, 'a');
      order.value = ['b'];
      await tester.pumpAndSettle();
      expect(toolbar.active, 'b');
      expect(editor.focusNode.skipTraversal, isFalse);
      await tester.pumpWidget(const SizedBox());
      expect(toolbar.items, isEmpty);
      order.dispose();
    },
  );

  testWidgets(
    'replacing toolbar items retains the editor and releases removed focus nodes',
    (tester) async {
      const field = ToolbarItem.input('f', 'Filter');
      final toolbar = ToolbarController(const [
        ToolbarItem.button('a', 'A'),
        field,
      ]);
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => Center(
              child: SdkToolbar(controller: toolbar, label: 'Tools'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      toolbar.focus('f');
      await tester.pump();
      await tester.enterText(find.byType(EditableText), 'draft');
      final before = tester.widget<EditableText>(find.byType(EditableText));
      toolbar.replaceParts(const [
        field,
        ToolbarItem.link('b', 'B', href: '#b'),
      ]);
      await tester.pump();
      final after = tester.widget<EditableText>(find.byType(EditableText));
      expect(after.controller, same(before.controller));
      expect(after.focusNode.hasPrimaryFocus, isTrue);
      expect(after.controller.text, 'draft');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(toolbar.active, 'b');
      toolbar.replaceParts(const [field]);
      await tester.pump();
      expect(after.focusNode.skipTraversal, isFalse);
    },
  );

  testWidgets(
    'vertical arrows keep a multiline toolbar editor focused at both ends',
    (tester) async {
      const notes = 'one two three four five six seven eight nine ten';
      final toolbar = ToolbarController(const [
        ToolbarItem.input('notes', 'Notes', multiline: true, initial: notes),
        ToolbarItem.button('next', 'Next'),
      ], vertical: true);
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => Center(
              child: SdkToolbar(controller: toolbar, label: 'Tools'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      toolbar.focus('notes');
      await tester.pumpAndSettle();
      final editor = tester.widget<EditableText>(find.byType(EditableText));
      for (final (offset, key) in [
        (0, LogicalKeyboardKey.arrowUp),
        (notes.length, LogicalKeyboardKey.arrowDown),
      ]) {
        editor.controller.selection = TextSelection.collapsed(offset: offset);
        await tester.sendKeyEvent(key);
        await tester.pump();
        expect(editor.focusNode.hasPrimaryFocus, isTrue);
        expect(toolbar.active, 'notes');
      }
    },
  );

  testWidgets('toolbar moves focus through a text field and activates a link', (
    tester,
  ) async {
    final visited = <String>[];
    final c = ToolbarController([
      const ToolbarItem.button('edit', 'Edit'),
      const ToolbarItem.input('f', 'Filter', initial: 'abc'),
      const ToolbarItem.link('docs', 'Docs', href: '/docs'),
    ]);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, __, ___) => Center(
            child: SdkToolbar(
              controller: c,
              label: 'Tools',
              onNavigate: visited.add,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    c.focus();
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(c.active, 'f');
    final edit = tester.widget<EditableText>(find.byType(EditableText));
    expect(edit.focusNode.hasPrimaryFocus, isTrue);
    expect(edit.controller.selection.extentOffset, 3);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(c.active, 'docs');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(visited, ['/docs']);
  });
}
