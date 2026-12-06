// Hand-made combobox, select and menu composed from the generic primitives
// with the parts upstream ships as features: select-all, create, chips,
// checkbox and radio items, item indicators and a context trigger.
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

Widget _app(Widget child) => WidgetsApp(
  color: const Color(0xffffffff),
  onGenerateRoute: (_) => PageRouteBuilder<void>(
    pageBuilder: (_, _, _) => Align(alignment: Alignment.topLeft, child: child),
  ),
);

Widget _selectAllRow(ListSelectAllState view) => GestureDetector(
  key: ValueKey(view.id),
  onTap: view.press,
  child: Semantics(
    checked: view.checked,
    mixed: view.indeterminate,
    enabled: !view.disabled,
    child: Text(
      '${view.label} ${view.checked
          ? '[x]'
          : view.indeterminate
          ? '[-]'
          : '[ ]'}',
    ),
  ),
);

const _people = [
  SelectOption('ada', 'Ada'),
  SelectOption('alan', 'Alan'),
  SelectOption('grace', 'Grace'),
];

void main() {
  testWidgets('an authored combobox selects all, removes chips and creates', (
    tester,
  ) async {
    final created = <String>[];
    final text = TextEditingController();
    final editorFocus = FocusNode();
    final chipFocus = <String, FocusNode>{};
    addTearDown(text.dispose);
    addTearDown(editorFocus.dispose);
    addTearDown(() {
      for (final node in chipFocus.values) {
        node.dispose();
      }
    });
    late List<String> value;
    await tester.pumpWidget(
      _app(
        SdkPrimitive(
          definition: comboboxPrimitive,
          options: SdkComboboxOptions.declarative(
            id: 'who',
            items: _people,
            multiple: true,
            defaultValue: const ['ada', 'alan', 'grace'],
            defaultOpen: true,
            selectAllLabel: 'Everyone',
            onCreate: created.add,
          ),
          builder: (instance) {
            final parts = instance.parts;
            value = instance.context.state;
            final editor = parts.input.resolve(null);
            if (text.text != editor.text) text.text = editor.text;
            final overflow = parts.chipsOverflow.resolve(null);
            final create = parts.create.resolve(null);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 200,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final fits = comboboxChipsThatFit(
                        available: constraints.maxWidth,
                        widths: [for (final _ in value) 60],
                        overflow: 40,
                        reserve: 40,
                      );
                      final next = fits < value.length ? fits : null;
                      WidgetsBinding.instance.addPostFrameCallback(
                        (_) => overflow.fit(next),
                      );
                      // Small text, so each chip's label and button fit
                      // its 60px.
                      return DefaultTextStyle(
                        style: const TextStyle(fontSize: 5),
                        child: Row(
                          children: [
                            for (final v in value)
                              Builder(
                                key: ValueKey(v),
                                builder: (_) {
                                  final chip = parts.chip.resolve(v);
                                  final remove = parts.chipRemove.resolve(v);
                                  if (chip.hidden) {
                                    return const SizedBox.shrink();
                                  }
                                  return Focus(
                                    focusNode: chipFocus.putIfAbsent(
                                      v,
                                      FocusNode.new,
                                    ),
                                    onKeyEvent: (_, event) {
                                      if (event is! KeyDownEvent) {
                                        return KeyEventResult.ignored;
                                      }
                                      final key = switch (event.logicalKey) {
                                        LogicalKeyboardKey.delete => 'Delete',
                                        LogicalKeyboardKey.escape => 'Escape',
                                        _ => '',
                                      };
                                      return chip.key(
                                            key,
                                            rtl: false,
                                            focus: (next) =>
                                                (next == null
                                                        ? editorFocus
                                                        : chipFocus[next]!)
                                                    .requestFocus(),
                                          )
                                          ? KeyEventResult.handled
                                          : KeyEventResult.ignored;
                                    },
                                    child: SizedBox(
                                      width: 60,
                                      child: Row(
                                        children: [
                                          Text(chip.label),
                                          GestureDetector(
                                            key: ValueKey('remove-$v'),
                                            onTap: remove.disabled
                                                ? null
                                                : remove.press,
                                            child: const Text('x'),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            if (!overflow.hidden)
                              SizedBox(
                                width: 40,
                                child: Text('+${overflow.count} more'),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                SizedBox(
                  width: 200,
                  child: EditableText(
                    controller: text,
                    focusNode: editorFocus,
                    style: const TextStyle(fontSize: 14),
                    cursorColor: const Color(0xff000000),
                    backgroundCursorColor: const Color(0xff888888),
                    onChanged: (next) => editor.edit(next),
                  ),
                ),
                for (final row in parts.viewport.resolve(null).rows)
                  if (row is SelectAllOption)
                    _selectAllRow(parts.selectAll.resolve(row.value))
                  else if (row is! ComboboxCreateOption)
                    Text(row.label),
                if (create.present)
                  GestureDetector(
                    onTap: create.pending ? null : create.press,
                    child: Text(create.label),
                  ),
              ],
            );
          },
        ),
      ),
    );
    await tester.pump();
    // Three 60px chips in 200px, beside a 40px overflow and 40px for the
    // input: the last one collapses.
    expect(find.text('+1 more'), findsOneWidget);
    expect(find.text('Grace'), findsOneWidget, reason: 'Only its option.');
    expect(find.text('Everyone [x]'), findsOneWidget);

    await tester.tap(find.text('Everyone [x]'));
    await tester.pump();
    expect(value, isEmpty);
    expect(find.text('Everyone [ ]'), findsOneWidget);
    await tester.tap(find.text('Everyone [ ]'));
    await tester.pump();
    await tester.pump();
    expect(value, ['ada', 'alan', 'grace']);

    await tester.tap(find.byKey(const ValueKey('remove-alan')));
    await tester.pump();
    await tester.pump();
    expect(value, ['ada', 'grace']);
    expect(find.text('+1 more'), findsNothing);

    chipFocus['ada']!.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    await tester.pump();
    expect(value, ['grace']);
    expect(chipFocus['grace']!.hasFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(editorFocus.hasFocus, isTrue);

    await tester.enterText(find.byType(EditableText), 'Kim');
    await tester.pump();
    await tester.tap(find.text('Create “Kim”'));
    await tester.pump();
    expect(created, ['Kim']);
    expect(text.text, '');
    expect(find.text('Create “Kim”'), findsNothing);
  });

  testWidgets('an authored select toggles the whole list and each group', (
    tester,
  ) async {
    late List<String> value;
    await tester.pumpWidget(
      _app(
        SdkPrimitive(
          definition: selectPrimitive,
          options: SdkSelectOptions.declarative(
            id: 'fruit',
            items: const [
              SelectOption('apple', 'Apple', group: 'Red'),
              SelectOption('cherry', 'Cherry', group: 'Red'),
              SelectOption('banana', 'Banana', group: 'Yellow'),
            ],
            multiple: true,
            defaultOpen: true,
            selectAllLabel: 'All fruit',
            groupSelectAllLabel: (group) => 'All $group',
          ),
          builder: (instance) {
            value = instance.context.state;
            final parts = instance.parts;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final row in parts.viewport.resolve(null).rows)
                  if (row is SelectAllOption)
                    _selectAllRow(parts.selectAll.resolve(row.value))
                  else
                    Text(
                      '${row.label}${parts.item.resolve(row.value).selected ? ' *' : ''}',
                    ),
              ],
            );
          },
        ),
      ),
    );
    await tester.tap(find.text('All Red [ ]'));
    await tester.pump();
    expect(value, ['apple', 'cherry']);
    expect(find.text('All Red [x]'), findsOneWidget);
    expect(find.text('All fruit [-]'), findsOneWidget);
    expect(find.text('All Yellow [ ]'), findsOneWidget);
    await tester.tap(find.text('All fruit [-]'));
    await tester.pump();
    expect(value, ['apple', 'cherry', 'banana']);
    expect(find.text('Banana *'), findsOneWidget);
    await tester.tap(find.text('All fruit [x]'));
    await tester.pump();
    expect(value, isEmpty);
  });

  testWidgets(
    'an authored context menu opens at the pointer and checks items',
    (tester) async {
      final payloads = <Object?>[];
      await tester.pumpWidget(
        _app(
          SdkPrimitive(
            definition: menuPrimitive,
            options: SdkMenuOptions.declarative(
              id: 'view',
              items: const [
                MenuEntry('wrap', 'Wrap lines', kind: MenuEntryKind.checkbox),
                MenuRadioGroup(
                  'size',
                  'Size',
                  initialValue: 'm',
                  children: [
                    MenuEntry(
                      'small',
                      'Small',
                      kind: MenuEntryKind.radio,
                      radioValue: 's',
                    ),
                    MenuEntry(
                      'medium',
                      'Medium',
                      kind: MenuEntryKind.radio,
                      radioValue: 'm',
                    ),
                  ],
                ),
              ],
              onPayloadChange: (change) => payloads.add(change.value),
            ),
            builder: (instance) {
              final parts = instance.parts;
              final area = parts.contextTrigger.resolve(
                const MenuTriggerProps('area', payload: 'row 7'),
              );
              final anchor = instance.api.controller.anchor;
              Widget item(
                String id,
                String label,
                bool checked,
                VoidCallback press,
              ) {
                final indicator = parts.itemIndicator.resolve(id);
                return GestureDetector(
                  key: ValueKey(id),
                  onTap: press,
                  child: Text('${indicator.checked ? '* ' : ''}$label'),
                );
              }

              final wrap = parts.checkboxItem.resolve('wrap');
              final group = parts.radioGroup.resolve('size');
              return SizedBox(
                width: 400,
                height: 300,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: GestureDetector(
                        key: const ValueKey('area'),
                        behavior: HitTestBehavior.opaque,
                        onSecondaryTapDown: area.disabled
                            ? null
                            : (details) => area.openAt(
                                point: (
                                  x: details.globalPosition.dx,
                                  y: details.globalPosition.dy,
                                ),
                              ),
                        child: Text(area.open ? 'open' : 'closed'),
                      ),
                    ),
                    if (parts.content.resolve(null).open)
                      Positioned(
                        key: const ValueKey('menu'),
                        left: anchor?.x ?? 0,
                        top: anchor?.y ?? 0,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            item('wrap', wrap.label, wrap.checked, wrap.press),
                            Text('size=${group.value}'),
                            for (final id in const ['small', 'medium'])
                              Builder(
                                builder: (_) {
                                  final radio = parts.radioItem.resolve(id);
                                  return item(
                                    id,
                                    radio.label,
                                    radio.checked,
                                    radio.press,
                                  );
                                },
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      );
      expect(find.text('closed'), findsOneWidget);
      await tester.tapAt(const Offset(120, 80), buttons: kSecondaryButton);
      await tester.pump();
      expect(find.text('open'), findsOneWidget);
      expect(payloads, ['row 7']);
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('menu'))),
        const Offset(120, 80),
      );

      expect(find.text('Wrap lines'), findsOneWidget);
      await tester.tap(find.text('Wrap lines'));
      await tester.pump();
      expect(find.text('* Wrap lines'), findsOneWidget);

      expect(find.text('size=m'), findsOneWidget);
      expect(find.text('* Medium'), findsOneWidget);
      await tester.tap(find.text('Small'));
      await tester.pump();
      expect(find.text('size=s'), findsOneWidget);
      expect(find.text('* Small'), findsOneWidget);
      expect(find.text('Medium'), findsOneWidget);
    },
  );
}
