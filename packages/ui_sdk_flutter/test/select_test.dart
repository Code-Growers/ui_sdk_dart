import 'package:flutter/widgets.dart';

import 'dart:ui' show CheckedState, PointerDeviceKind;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  for (final combo in [false, true]) {
    testWidgets(
      'group and list select-all rows expose mixed and checked semantics (combobox=$combo)',
      (tester) async {
        const items = [
          SelectOption('a', 'Almond', group: 'Nuts'),
          SelectOption('b', 'Brazil', group: 'Nuts'),
          SelectOption('k', 'Kiwi'),
        ];
        final select = SelectController(
          items,
          multiple: true,
          initialValues: ['b'],
          selectAllLabel: 'All matches',
          groupSelectAllLabel: (s) => 'All $s',
        );
        final box = ComboboxController(
          items,
          multiple: true,
          initial: ['b'],
          selectAllLabel: 'All matches',
          groupSelectAllLabel: (s) => 'All $s',
        );
        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xff333333),
            onGenerateRoute: (_) => PageRouteBuilder<void>(
              pageBuilder: (_, _, _) => Align(
                child: combo
                    ? SdkCombobox(label: 'Choices', controller: box)
                    : SdkSelect(
                        label: 'Choices',
                        controller: select,
                        triggerBuilder: (_, _, _) => const Text('Choose'),
                        optionBuilder: (o, _, _) => Text(o.label),
                      ),
              ),
            ),
          ),
        );
        if (combo) {
          box.show();
        } else {
          select.open();
        }
        await tester.pumpAndSettle();
        CheckedState state(String label) => find.semantics
            .byLabel(label)
            .evaluate()
            .single
            .flagsCollection
            .isChecked;
        expect(state('All Nuts'), CheckedState.mixed);
        await tester.tap(find.text('All Nuts'));
        await tester.pumpAndSettle();
        expect(state('All Nuts'), CheckedState.isTrue);
        expect(state('All matches'), CheckedState.mixed);
        await tester.tap(find.text('All matches'));
        await tester.pumpAndSettle();
        expect(state('All matches'), CheckedState.isTrue);
        await tester.tap(find.text('All Nuts'));
        await tester.pumpAndSettle();
        expect(combo ? box.selected : select.selectedValues, ['k']);
        expect(state('All Nuts'), CheckedState.isFalse);
      },
    );
  }

  for (final virtual in [false, true]) {
    testWidgets(
      'Select reveals highlights without moving its page (virtual=$virtual)',
      (tester) async {
        final c = SelectController([
          for (var i = 0; i < 100; i++) SelectOption('$i', 'Row $i'),
        ], initial: '90');
        final outer = ScrollController();
        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xff333333),
            onGenerateRoute: (_) => PageRouteBuilder<void>(
              pageBuilder: (_, _, _) => SingleChildScrollView(
                controller: outer,
                child: Column(
                  children: [
                    const SizedBox(height: 100),
                    SdkSelect(
                      label: 'Choice',
                      controller: c,
                      virtualFocus: virtual,
                      triggerBuilder: (_, _, _) => const Text('Choose'),
                      optionBuilder: (row, _, _) =>
                          SizedBox(height: 28, child: Text(row.label)),
                    ),
                    const SizedBox(height: 1200),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Choose'));
        await tester.pumpAndSettle();
        void check(String value) {
          final item = find.text('Row $value');
          final panel = find
              .ancestor(of: item, matching: find.byType(SingleChildScrollView))
              .first;
          final row = tester.getRect(item), box = tester.getRect(panel);
          expect(row.top, greaterThanOrEqualTo(box.top - 1));
          expect(row.bottom, lessThanOrEqualTo(box.bottom + 1));
          expect(outer.offset, 0);
        }

        check('90');
        c.highlight('2');
        await tester.pumpAndSettle();
        check('2');
        final y = tester.getTopLeft(find.text('Row 2')).dy;
        c.highlight('3');
        await tester.pumpAndSettle();
        check('3');
        expect(tester.getTopLeft(find.text('Row 2')).dy, y);
        await tester.pumpWidget(const SizedBox());
        outer.dispose();
      },
    );
  }

  for (final family in ['select', 'combobox', 'autocomplete']) {
    for (final sheet in [false, true]) {
      testWidgets(
        '$family retains hidden content only when requested (sheet=$sheet)',
        (tester) async {
          const choices = [SelectOption('one', 'One')];
          final select = SelectController(choices);
          final suggestions = family == 'autocomplete'
              ? AutocompleteController(choices)
              : ComboboxController(choices);
          final headerFocus = FocusNode();
          addTearDown(headerFocus.dispose);
          var retain = false;
          late StateSetter rebuild;
          final completed = <bool>[];
          const headerKey = ValueKey('header-state');
          final header = StatefulBuilder(
            key: headerKey,
            builder: (_, __) =>
                Focus(focusNode: headerFocus, child: const Text('Results')),
          );
          final presentation = sheet
              ? PopupPresentation.sheet
              : PopupPresentation.popover;
          await tester.pumpWidget(
            WidgetsApp(
              color: const Color(0xffffffff),
              onGenerateRoute: (_) => PageRouteBuilder<void>(
                pageBuilder: (_, __, ___) => StatefulBuilder(
                  builder: (_, setState) {
                    rebuild = setState;
                    return switch (family) {
                      'select' => SdkSelect(
                        label: 'Item',
                        controller: select,
                        header: header,
                        presentation: presentation,
                        keepMounted: retain,
                        onOpenChangeComplete: completed.add,
                        triggerBuilder: (_, __, ___) => const Text('Choose'),
                        optionBuilder: (o, _, __) => Text(o.label),
                      ),
                      'autocomplete' => SdkAutocomplete(
                        label: 'Item',
                        controller: suggestions as AutocompleteController,
                        header: header,
                        presentation: presentation,
                        keepMounted: retain,
                        onOpenChangeComplete: completed.add,
                      ),
                      _ => SdkCombobox(
                        label: 'Item',
                        controller: suggestions,
                        header: header,
                        presentation: presentation,
                        keepMounted: retain,
                        onOpenChangeComplete: completed.add,
                      ),
                    };
                  },
                ),
              ),
            ),
          );
          final anyHeader = find.byKey(headerKey, skipOffstage: false);
          expect(anyHeader, findsNothing);
          rebuild(() => retain = true);
          await tester.pumpAndSettle();
          final state = tester.state(anyHeader);
          expect(headerFocus.canRequestFocus, isFalse);
          for (var i = 0; i < 2; i++) {
            if (family == 'select') {
              select.open();
            } else {
              suggestions.show();
            }
            await tester.pumpAndSettle();
            expect(tester.state(find.byKey(headerKey)), same(state));
            expect(headerFocus.canRequestFocus, isTrue);
            if (family == 'select') {
              select.dismiss();
            } else {
              suggestions.dismiss();
            }
            await tester.pumpAndSettle();
            expect(find.byKey(headerKey), findsNothing);
            expect(headerFocus.canRequestFocus, isFalse);
            expect(tester.state(anyHeader), same(state));
          }
          rebuild(() => retain = false);
          await tester.pumpAndSettle();
          expect(anyHeader, findsNothing);
          expect(completed, [true, false, true, false]);
        },
      );
    }
  }

  testWidgets(
    'a desktop Select commits IME filtering when the composing range clears',
    (tester) async {
      final changes = <(String, bool)>[];
      final c = SelectController(const [
        SelectOption('ja', '東京'),
        SelectOption('en', 'London'),
      ], onQueryChange: (event) => changes.add((event.value, event.composing)));
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => Center(
              child: SdkSelect(
                controller: c,
                label: 'Cities',
                searchLabel: 'Search',
                triggerBuilder: (_, _, _) => const Text('Open'),
                optionBuilder: (o, _, _) => Text(o.label),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      final editor = find.byType(EditableText);
      await tester.enterText(editor, 'Lon');
      const provisional = TextEditingValue(
        text: '東',
        selection: TextSelection.collapsed(offset: 1),
        composing: TextRange(start: 0, end: 1),
      );
      tester.testTextInput.updateEditingValue(provisional);
      await tester.pumpAndSettle();
      expect(find.text('London'), findsOneWidget);
      expect(find.text('東京'), findsNothing);
      tester.testTextInput.updateEditingValue(
        provisional.copyWith(composing: TextRange.empty),
      );
      await tester.pumpAndSettle();
      expect(find.text('東京'), findsOneWidget);
      expect(changes, [('Lon', false), ('東', true), ('東', false)]);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  for (final modality in PopupModality.values) {
    testWidgets('outside press follows ${modality.name} select policy', (
      tester,
    ) async {
      final c = SelectController(const [SelectOption('a', 'Alpha')]);
      var activations = 0;
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, __, ___) => Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GestureDetector(
                    onTap: () => activations++,
                    child: const Text('Background'),
                  ),
                  const SizedBox(height: 30),
                  SdkSelect(
                    controller: c,
                    label: 'Letters',
                    modality: modality,
                    triggerBuilder: (_, __, ___) => const Text('Trigger'),
                    optionBuilder: (option, _, __) => Text(option.label),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      final outside = tester.getCenter(find.text('Background'));
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      expect(c.isOpen, true);
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is ModalBarrier && widget.semanticsLabel == 'Letters',
        ),
        modality == PopupModality.modal ? findsOneWidget : findsNothing,
      );
      await tester.tapAt(outside);
      await tester.pumpAndSettle();
      expect(c.isOpen, false);
      expect(activations, modality == PopupModality.nonmodal ? 1 : 0);
    });
  }

  for (final presentation in [
    PopupPresentation.popover,
    PopupPresentation.sheet,
  ]) {
    testWidgets('select focuses actual options in ${presentation.name}', (
      tester,
    ) async {
      final c = SelectController(const [
        SelectOption('a', 'Alpha'),
        SelectOption('b', 'Beta', disabled: true),
        SelectOption('g', 'Gamma'),
      ]);
      final after = FocusNode();
      addTearDown(after.dispose);
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, __, ___) => Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SdkSelect(
                    controller: c,
                    label: 'Letters',
                    presentation: presentation,
                    virtualFocus: false,
                    triggerBuilder: (_, __, ___) => const Text('Trigger'),
                    optionBuilder: (option, _, __) => Text(option.label),
                  ),
                  Focus(focusNode: after, child: const Text('After')),
                ],
              ),
            ),
          ),
        ),
      );
      Future<void> send(LogicalKeyboardKey key) async {
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
      }

      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        'Select option Alpha',
      );
      await send(LogicalKeyboardKey.arrowDown);
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        'Select option Gamma',
      );
      await send(LogicalKeyboardKey.escape);
      expect(c.isOpen, false);
      await send(LogicalKeyboardKey.arrowDown);
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        'Select option Alpha',
      );
      if (presentation == PopupPresentation.popover) {
        await send(LogicalKeyboardKey.tab);
        expect(c.isOpen, false);
        expect(after.hasPrimaryFocus, true);
      } else {
        await send(LogicalKeyboardKey.pageDown);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
        await tester.pumpAndSettle();
        expect(c.selected, 'g');
      }
    });
  }

  testWidgets(
    'clearing a multi-select keeps the overlay and full semantic control intact',
    (tester) async {
      final c = SelectController(
        const [
          SelectOption('a', 'Alpha'),
          SelectOption('b', 'Beta'),
          SelectOption('c', 'Gamma'),
        ],
        multiple: true,
        initialValues: ['a', 'b', 'c'],
      );
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, __, ___) => Center(
              child: SdkSelect(
                controller: c,
                label: 'Letters',
                clearLabel: 'Clear selection',
                maxLabels: 1,
                triggerBuilder: (_, __, ___) => const Text('Trigger'),
                optionBuilder: (option, _, __) => Text(option.label),
              ),
            ),
          ),
        ),
      );
      expect(
        tester.getSemantics(find.text('Trigger')).getSemanticsData().value,
        'Alpha and 2 more',
      );
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      expect(find.text('Gamma'), findsOneWidget);
      await tester.tap(find.text('Clear selection'));
      await tester.pumpAndSettle();
      expect(c.selectedValues, isEmpty);
      expect(c.isOpen, true);
      expect(find.text('Gamma'), findsOneWidget);
      expect(find.text('Clear selection'), findsNothing);
      semantics.dispose();
    },
  );

  testWidgets('mouse alignment overlaps a selected row and touch opens below', (
    tester,
  ) async {
    final c = SelectController(const [
      SelectOption('a', 'Alpha'),
      SelectOption('b', 'Beta'),
      SelectOption('c', 'Gamma'),
    ], initial: 'b');
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, __, ___) => Center(
            child: SdkSelect(
              controller: c,
              label: 'Letter',
              alignItemWithTrigger: true,
              triggerBuilder: (_, __, ___) => const Text('Trigger'),
              optionBuilder: (option, _, __) => Text(option.label),
            ),
          ),
        ),
      ),
    );
    final trigger = find.text('Trigger');
    await tester.tap(trigger, kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(
      tester.getCenter(find.text('Beta')).dy,
      closeTo(tester.getCenter(trigger).dy, 1),
    );
    c.dismiss();
    await tester.pumpAndSettle();
    await tester.tap(trigger);
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('Alpha')).dy,
      greaterThan(tester.getBottomRight(trigger).dy),
    );
  });

  testWidgets(
    'select sheet anchors to the bottom, accepts keys and restores focus',
    (tester) async {
      final c = SelectController(const [
        SelectOption('a', 'Alpha'),
        SelectOption('b', 'Beta'),
      ]);
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, __, ___) => Center(
              child: SdkSelect(
                controller: c,
                label: 'Letter',
                presentation: PopupPresentation.sheet,
                triggerBuilder: (o, _, __) => Text(o?.label ?? 'Pick'),
                optionBuilder: (o, _, __) => Text(o.label),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Pick'));
      await tester.pumpAndSettle();
      expect(tester.getBottomLeft(find.text('Beta')).dy, closeTo(600, 1));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(c.selected, 'b');
      expect(c.isOpen, false);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(c.isOpen, true);
      c.dismiss();
      await tester.pumpAndSettle();
    },
  );
  testWidgets(
    'searchable overlay retains focus while filtering and commits the result',
    (tester) async {
      final c = SelectController([
        const SelectOption('a', 'Álpha'),
        const SelectOption('b', 'Beta'),
      ]);
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff000000),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, __, ___) => Center(
              child: SdkSelect(
                controller: c,
                label: 'Letter',
                searchLabel: 'Filter letters',
                header: const Text('Choices'),
                empty: const Text('No letter matches'),
                arrow: const Text('Arrow'),
                triggerBuilder: (o, _, __) => Text(o?.label ?? 'Pick'),
                optionBuilder: (o, _, __) => Text(o.label),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pick'));
      await tester.pumpAndSettle();
      expect(find.text('Choices'), findsOneWidget);
      expect(find.text('Arrow'), findsOneWidget);
      expect(find.bySemanticsLabel('Arrow'), findsNothing);
      await tester.enterText(find.byType(EditableText), 'missing');
      await tester.pump();
      expect(find.text('No letter matches'), findsOneWidget);
      await tester.enterText(find.byType(EditableText), 'alp');
      await tester.pump();
      expect(find.text('No letter matches'), findsNothing);
      expect(c.visible.single.value, 'a');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(c.selected, 'a');
      expect(find.byType(EditableText), findsNothing);
    },
  );

  testWidgets(
    'multiple selections survive overlay updates and validate and reset with Form',
    (tester) async {
      final key = GlobalKey<FormState>();
      final c = SelectController(
        const [SelectOption('a', 'Alpha'), SelectOption('b', 'Beta')],
        multiple: true,
        required: true,
      );
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff000000),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, __, ___) => Form(
              key: key,
              child: SdkSelect(
                controller: c,
                label: 'Letters',
                triggerBuilder: (_, __, ___) => const Text('Pick'),
                multiTriggerBuilder: (items, _, __) =>
                    Text('Pick ${items.map((o) => o.label).join(",")}'),
                optionBuilder: (o, _, __) => Text(o.label),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(key.currentState!.validate(), false);
      c.open();
      await tester.pump();
      await tester.tap(find.text('Beta'));
      await tester.pump();
      expect(c.isOpen, true);
      expect(find.text('Pick Beta'), findsOneWidget);
      expect(key.currentState!.validate(), true);
      key.currentState!.reset();
      await tester.pump();
      expect(c.isOpen, false);
      expect(c.selectedValues, isEmpty);
      expect(find.text('Pick '), findsOneWidget);
    },
  );

  testWidgets(
    'popup previews, cancels and commits using keyboard and pointer',
    (tester) async {
      final c = SelectController(const [
        SelectOption('a', 'Alpha'),
        SelectOption('b', 'Beta', disabled: true),
        SelectOption('c', 'Charlie'),
      ], initial: 'a');
      final changes = <String>[];
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff000000),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, __, ___) => Center(
              child: SdkSelect(
                controller: c,
                label: 'Letter',
                triggerBuilder: (item, open, focused) =>
                    Text('Value ${item?.label}'),
                optionBuilder: (item, active, selected) => Text(item.label),
                onChanged: changes.add,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Value Alpha'));
      await tester.pump();
      expect(find.text('Charlie'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      expect(c.active, 'c');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(find.text('Charlie'), findsNothing);
      expect(changes, isEmpty);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      await tester.tap(find.text('Charlie'));
      await tester.pump();
      expect(find.text('Value Charlie'), findsOneWidget);
      expect(changes, ['c']);
      c.open();
      await tester.pump();
      expect(find.text('Alpha'), findsOneWidget);
      c.choose('a');
      await tester.pump();
      expect(find.text('Value Alpha'), findsOneWidget);
      expect(find.text('Charlie'), findsNothing);
      expect(changes, ['c']);
    },
  );
}
