import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

/// An authored toolbar control wired through its typed slot.
class _Item extends StatelessWidget {
  const _Item(this.slot, this.id, {super.key, this.properties = const {}});
  final String slot;
  final String? id;
  final Map<String, Object?> properties;
  static final _keys = {
    LogicalKeyboardKey.arrowLeft: 'ArrowLeft',
    LogicalKeyboardKey.arrowRight: 'ArrowRight',
    LogicalKeyboardKey.arrowUp: 'ArrowUp',
    LogicalKeyboardKey.arrowDown: 'ArrowDown',
    LogicalKeyboardKey.home: 'Home',
    LogicalKeyboardKey.end: 'End',
  };

  @override
  Widget build(BuildContext context) {
    final parts = toolbarPrimitive.of(context).parts;
    return SdkPrimitivePart(
      slot: slot,
      properties: {if (id != null) 'id': id, ...properties},
      builder: (props) {
        final view = (slot == 'link' ? parts.link : parts.button).resolve(
          props['id'] as String,
        );
        return Focus(
          skipTraversal: !view.tabStop,
          canRequestFocus: view.focusable,
          onFocusChange: (focused) {
            if (focused) view.didFocus();
          },
          onKeyEvent: (_, event) {
            final key = _keys[event.logicalKey];
            if (event is KeyUpEvent || key == null) {
              return KeyEventResult.ignored;
            }
            return view.navigate(
                  key,
                  rtl: Directionality.of(context) == TextDirection.rtl,
                )
                ? KeyEventResult.handled
                : KeyEventResult.ignored;
          },
          child: Text(
            '${id ?? 'unnamed'}${view.disabled ? ' (disabled)' : ''}',
          ),
        );
      },
    );
  }
}

void main() {
  testWidgets(
    'authored toolbar parts rove in tree order and respect groups and fieldsets',
    (tester) async {
      late ToolbarApi api;
      final order = ValueNotifier(['bold', 'group', 'unnamed']);
      final disabled = ValueNotifier(false);
      final children = <String, Widget>{
        'bold': const _Item('button', 'bold', key: ValueKey('bold')),
        'group': SdkPrimitivePart(
          key: const ValueKey('group'),
          slot: 'group',
          properties: const {'disabled': true},
          builder: (_) => const Wrap(
            children: [
              _Item('link', 'docs'),
              _Item(
                'button',
                'clear',
                properties: {'focusableWhenDisabled': false},
              ),
            ],
          ),
        ),
        'unnamed': const _Item('button', null, key: ValueKey('unnamed')),
      };
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: ValueListenableBuilder<bool>(
            valueListenable: disabled,
            builder: (_, off, _) => SdkFieldSet(
              legend: 'Edit',
              disabled: off,
              children: [
                SdkPrimitive(
                  definition: toolbarPrimitive,
                  options: const SdkToolbarOptions.declarative(),
                  builder: (instance) {
                    api = instance.api;
                    return ValueListenableBuilder<List<String>>(
                      valueListenable: order,
                      builder: (_, keys, _) =>
                          Wrap(children: [for (final k in keys) children[k]!]),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      FocusNode node(String prefix) =>
          Focus.of(tester.element(find.textContaining(prefix)));
      String? focused() => [
        'bold',
        'docs',
        'clear',
        'unnamed',
      ].where((id) => node(id).hasPrimaryFocus).firstOrNull;

      expect(find.text('docs (disabled)'), findsOneWidget);
      expect(node('clear').canRequestFocus, isFalse);
      expect(node('bold').skipTraversal, isFalse);
      expect(node('docs').skipTraversal, isTrue);
      api.focus();
      await tester.pump();
      expect(focused(), 'bold');
      final visited = <String?>[];
      for (var i = 0; i < 3; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump();
        visited.add(focused());
      }
      expect(visited, ['docs', 'unnamed', 'bold']);
      api.focus('docs');
      await tester.pump();
      expect(focused(), 'docs');
      expect(node('docs').skipTraversal, isFalse);

      order.value = ['unnamed', 'bold', 'group'];
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.pump();
      expect(focused(), 'unnamed');

      disabled.value = true;
      await tester.pumpAndSettle();
      expect(find.text('bold (disabled)'), findsOneWidget);
      expect(find.text('unnamed (disabled)'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      order.dispose();
      disabled.dispose();
    },
  );

  testWidgets(
    'toggles and toggle groups join a typed toolbar and its disabled groups',
    (tester) async {
      late ToolbarApi api;
      final align = ToggleGroupController([]);
      final format = ToggleGroupController(const [
        ToggleItem('bold', 'Bold'),
        ToggleItem('italic', 'Italic'),
      ], multiple: true);
      addTearDown(format.dispose);
      final showAlign = ValueNotifier(true);
      final wrapped = <bool>[];
      final nodes = <String, FocusNode>{};
      Widget tracked(String key) => Builder(
        builder: (context) {
          nodes[key] = Focus.of(context);
          return Text(key);
        },
      );
      Widget toggle(String key, {String? value}) => SdkToggle(
        key: ValueKey(key),
        value: value,
        label: key,
        onChanged: value == null ? wrapped.add : null,
        child: tracked(key),
      );
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => Center(
              child: SdkPrimitive(
                definition: toolbarPrimitive,
                options: const SdkToolbarOptions.declarative(),
                builder: (instance) {
                  api = instance.api;
                  return ValueListenableBuilder<bool>(
                    valueListenable: showAlign,
                    builder: (_, show, _) => Wrap(
                      children: [
                        const _Item('button', 'cut'),
                        if (show)
                          SdkPrimitive(
                            definition: toggleGroupPrimitive,
                            options: ToggleGroupOptions(controller: align),
                            builder: (_) => SdkPrimitivePart(
                              slot: 'group',
                              builder: (_) => Wrap(
                                children: [
                                  toggle('left', value: 'left'),
                                  toggle('right', value: 'right'),
                                ],
                              ),
                            ),
                          ),
                        SdkToggleGroup(
                          label: 'Format',
                          controller: format,
                          builder: (item, _) => tracked(item.value),
                        ),
                        SdkPrimitivePart(
                          slot: 'group',
                          properties: const {'disabled': true},
                          builder: (_) => SdkPrimitivePart(
                            slot: 'button',
                            properties: const {'id': 'wrap-slot'},
                            builder: (_) => toggle('wrap'),
                          ),
                        ),
                        const _Item('button', 'more'),
                      ],
                    ),
                  );
                },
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
          api.controller.active;
      List<String> stops() => [
        for (final entry in nodes.entries)
          if (!entry.value.skipTraversal &&
              entry.value.context?.mounted == true)
            entry.key,
      ];

      expect(api.controller.items, hasLength(7));
      expect(stops(), isEmpty);
      api.focus('cut');
      await tester.pump();
      final visited = <String?>[];
      for (var i = 0; i < 7; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump();
        visited.add(focused());
      }
      expect(visited, [
        'left',
        'right',
        'bold',
        'italic',
        'wrap',
        'more',
        'cut',
      ]);
      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(focused(), 'wrap');
      expect(find.text('wrap'), findsOneWidget);

      // The disabled group keeps the toggle focusable but blocks its press.
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.tap(find.text('wrap'));
      await tester.pumpAndSettle();
      expect(wrapped, isEmpty);
      await tester.tap(find.text('right'));
      await tester.pumpAndSettle();
      expect(align.value, ['right']);
      expect(stops(), ['right']);
      await tester.tap(find.text('italic'));
      await tester.pumpAndSettle();
      expect(format.value, ['italic']);
      expect(align.value, ['right']);
      expect(stops(), ['italic']);

      align.focus('left');
      await tester.pumpAndSettle();
      expect(focused(), 'left');
      expect(stops(), ['left']);
      format.focus('bold');
      await tester.pumpAndSettle();
      expect(focused(), 'bold');
      expect(stops(), ['bold']);

      showAlign.value = false;
      await tester.pumpAndSettle();
      expect(api.controller.items, hasLength(5));
      api.focus('cut');
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(focused(), 'bold');
      showAlign.value = true;
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(focused(), 'right');
    },
  );

  testWidgets('arrow keys enter an authored field at the edge they came from', (
    tester,
  ) async {
    late ToolbarApi api;
    final text = TextEditingController(text: 'abc');
    final node = FocusNode();
    addTearDown(text.dispose);
    addTearDown(node.dispose);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => Center(
            child: SdkPrimitive(
              definition: toolbarPrimitive,
              options: const SdkToolbarOptions.declarative(),
              builder: (instance) {
                api = instance.api;
                return Wrap(
                  children: [
                    const _Item('button', 'bold'),
                    SdkPrimitivePart(
                      slot: 'input',
                      properties: const {'id': 'find'},
                      builder: (props) {
                        final view = instance.parts.input.resolve('find');
                        return Focus(
                          onKeyEvent: (_, event) {
                            final key = switch (event.logicalKey) {
                              LogicalKeyboardKey.arrowLeft => 'ArrowLeft',
                              LogicalKeyboardKey.arrowRight => 'ArrowRight',
                              _ => null,
                            };
                            if (event is KeyUpEvent || key == null) {
                              return KeyEventResult.ignored;
                            }
                            final selection = text.selection;
                            return view.navigate(
                                  key,
                                  selection: (
                                    start: selection.start,
                                    end: selection.end,
                                    length: text.text.length,
                                  ),
                                )
                                ? KeyEventResult.handled
                                : KeyEventResult.ignored;
                          },
                          child: SizedBox(
                            width: 80,
                            child: EditableText(
                              controller: text,
                              focusNode: node,
                              style: const TextStyle(),
                              cursorColor: const Color(0xff000000),
                              backgroundCursorColor: const Color(0xff888888),
                              onChanged: (_) {},
                            ),
                          ),
                        );
                      },
                    ),
                    const _Item('button', 'more'),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    text.selection = const TextSelection.collapsed(offset: 1);
    api.focus('bold');
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(node.hasPrimaryFocus, isTrue);
    expect(text.selection, const TextSelection.collapsed(offset: 3));
    // A caret inside the field moves within it.
    text.selection = const TextSelection.collapsed(offset: 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(node.hasPrimaryFocus, isTrue);
    text.selection = const TextSelection.collapsed(offset: 3);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(api.controller.active, 'more');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(node.hasPrimaryFocus, isTrue);
    expect(text.selection, const TextSelection.collapsed(offset: 0));
  });
}
