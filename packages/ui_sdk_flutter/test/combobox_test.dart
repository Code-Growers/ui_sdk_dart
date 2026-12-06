import 'dart:async';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  // Ported from combobox-popup-input.test.ts.
  testWidgets('deleting the search in a popup keeps the selection', (
    tester,
  ) async {
    final changes = <List<String>>[];
    final c = ComboboxController(
      const [SelectOption('jp', 'Japan'), SelectOption('de', 'Germany')],
      initial: ['jp'],
      onChange: (change) => changes.add(change.value),
    );
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xff333333),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => Align(
            child: SdkCombobox(
              controller: c,
              label: 'Country',
              triggerLabel: 'Country',
              inputInPopup: true,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Japan'));
    await tester.pumpAndSettle();
    expect(c.isOpen, true);
    final field = find.byType(EditableText);
    await tester.enterText(field, 'ger');
    await tester.pumpAndSettle();
    await tester.enterText(field, '');
    await tester.pumpAndSettle();
    expect(c.formValue, 'jp');
    c.dismiss(reason: SuggestionReason.focusOut);
    await tester.pumpAndSettle();
    expect(c.formValue, 'jp');
    expect(changes, isEmpty);
    expect(find.text('Japan'), findsOneWidget);
  });

  for (final presentation in [
    PopupPresentation.popover,
    PopupPresentation.sheet,
  ]) {
    testWidgets(
      'a trigger opens a popup-only editor and regains focus on selection ($presentation)',
      (tester) async {
        final c = ComboboxController(
          const [SelectOption('a', 'Almond'), SelectOption('b', 'Brazil')],
          initial: ['b'],
        );
        final saved = <Object?>[];
        final form = GlobalKey<FormState>();
        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xff333333),
            onGenerateRoute: (_) => PageRouteBuilder<void>(
              pageBuilder: (_, _, _) => Form(
                key: form,
                child: Align(
                  child: SdkCombobox(
                    controller: c,
                    label: 'Nuts',
                    triggerLabel: 'Choose nuts',
                    inputInPopup: true,
                    presentation: presentation,
                    onSaved: saved.add,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final field = find.byType(EditableText);
        expect(field, findsNothing);
        expect(find.text('Brazil'), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
        expect(c.isOpen, true);
        expect(
          tester.widget<EditableText>(field).focusNode.hasPrimaryFocus,
          true,
        );
        await tester.enterText(field, 'Al');
        await tester.pumpAndSettle();
        await tester.tap(find.text('Almond'));
        await tester.pumpAndSettle();
        expect(c.isOpen, false);
        expect(field, findsNothing);
        expect(find.text('Almond'), findsOneWidget);
        form.currentState!.save();
        expect(saved, ['a']);
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pumpAndSettle();
        expect(c.isOpen, true);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(c.isOpen, false);
      },
    );
  }

  testWidgets(
    'popup header focus stays inside and a focus-out close can be vetoed',
    (tester) async {
      final reasons = <SuggestionReason>[];
      var veto = true;
      final c = ComboboxController(
        const [SelectOption('a', 'Almond')],
        onOpenChange: (event) {
          if (!event.value) {
            reasons.add(event.reason);
            if (veto) event.cancel();
          }
        },
      );
      final header = FocusNode(), outside = FocusNode();
      addTearDown(header.dispose);
      addTearDown(outside.dispose);
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff333333),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => Column(
              children: [
                SdkCombobox(
                  label: 'Choice',
                  controller: c,
                  header: Focus(focusNode: header, child: const Text('Header')),
                ),
                Focus(focusNode: outside, child: const Text('Next field')),
              ],
            ),
          ),
        ),
      );
      final editor = tester
          .widget<EditableText>(find.byType(EditableText))
          .focusNode;
      editor.requestFocus();
      c.show();
      await tester.pumpAndSettle();
      header.requestFocus();
      await tester.pumpAndSettle();
      expect(header.hasPrimaryFocus, true);
      expect(reasons, isEmpty);
      outside.requestFocus();
      await tester.pumpAndSettle();
      expect(reasons, [SuggestionReason.focusOut]);
      expect(c.isOpen, true);
      veto = false;
      editor.requestFocus();
      await tester.pump();
      outside.requestFocus();
      await tester.pumpAndSettle();
      expect(reasons, [SuggestionReason.focusOut, SuggestionReason.focusOut]);
      expect(c.isOpen, false);
    },
  );

  testWidgets('a pending create row remains disabled and announces its work', (
    tester,
  ) async {
    final save = Completer<void>();
    final calls = <String>[];
    final c = ComboboxController(
      const [],
      multiple: true,
      onCreate: (text) {
        calls.add(text);
        return save.future;
      },
    );
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xff333333),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => Align(
            child: SdkCombobox(
              label: 'Tags',
              controller: c,
              pendingAnnouncement: 'Saving tag',
              optionBuilder: (o, _, _) => Text(
                o is ComboboxCreateOption && o.pending
                    ? 'Saving ${o.query}'
                    : o.label,
              ),
            ),
          ),
        ),
      ),
    );
    final field = find.byType(EditableText);
    await tester.enterText(field, 'abc');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create “abc”'));
    await tester.pump();
    expect(find.text('Saving abc'), findsOneWidget);
    await tester.tap(find.text('Saving abc'));
    expect(calls, ['abc']);
    await tester.pump(const Duration(seconds: 1));
    expect(find.semantics.byLabel('Saving tag'), findsOne);
    await tester.enterText(field, 'abcd');
    save.complete();
    await tester.pumpAndSettle();
    expect(c.query, 'abcd');
    expect(find.text('Create “abcd”'), findsOneWidget);
    expect(find.semantics.byLabel('Saving tag'), findsNothing);
    c.dispose();
  });

  for (final rtl in [true, false]) {
    testWidgets(
      'one-line chips follow layout, semantics and keyboard focus (rtl=$rtl)',
      (tester) async {
        const options = [
          SelectOption('a', 'Alpha'),
          SelectOption('b', 'Beta'),
          SelectOption('c', 'Charleston Harbor'),
        ];
        final model = ComboboxController(
          options,
          multiple: true,
          initial: ['a', 'b', 'c'],
        );
        const reserve = 48.0;
        var width = 700.0;
        late StateSetter resize;
        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xff333333),
            onGenerateRoute: (_) => PageRouteBuilder<void>(
              pageBuilder: (_, _, _) => Directionality(
                textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
                child: Align(
                  alignment: Alignment.topLeft,
                  child: StatefulBuilder(
                    builder: (_, update) {
                      resize = update;
                      return SizedBox(
                        width: width,
                        child: SdkCombobox(
                          label: 'Tags',
                          controller: model,
                          collapseChips: true,
                          chipEditorMinWidth: reserve,
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final field = find.byType(EditableText);
        final editor = tester.widget<EditableText>(field);
        double w(String label) => tester.getSize(find.text(label)).width;
        expect(find.text('Charleston Harbor').hitTestable(), findsOneWidget);
        expect(
          find.semantics.byLabel(RegExp('Remove Charleston Harbor')),
          findsOne,
        );
        final medium = reserve + w('Alpha') + w('Beta') + w('+0 more') + 1;
        resize(() => width = medium);
        await tester.pumpAndSettle();
        expect(find.text('+1 more').hitTestable(), findsOneWidget);
        expect(find.text('Charleston Harbor').hitTestable(), findsNothing);
        expect(
          find.semantics.byLabel(RegExp('Remove Charleston Harbor')),
          findsNothing,
        );
        expect(tester.getSize(field).width, greaterThanOrEqualTo(reserve));
        expect(
          rtl
              ? tester.getCenter(field).dx <
                    tester.getCenter(find.text('Alpha')).dx
              : tester.getCenter(field).dx >
                    tester.getCenter(find.text('Alpha')).dx,
          true,
        );
        expect(model.selected, ['a', 'b', 'c']);
        await tester.showKeyboard(field);
        editor.controller.selection = const TextSelection.collapsed(offset: 0);
        final back = rtl
            ? LogicalKeyboardKey.arrowRight
            : LogicalKeyboardKey.arrowLeft;
        await tester.sendKeyEvent(back);
        await tester.pumpAndSettle();
        expect(editor.focusNode.hasPrimaryFocus, false);
        model.setValue(['c', 'a', 'b']);
        await tester.pumpAndSettle();
        expect(editor.focusNode.hasPrimaryFocus, true);
        model.setValue(['a', 'b', 'c']);
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(back);
        await tester.pumpAndSettle();
        expect(editor.focusNode.hasPrimaryFocus, false);
        resize(() => width = reserve + w('+1 more') + 1);
        await tester.pumpAndSettle();
        expect(find.text('+3 more').hitTestable(), findsOneWidget);
        expect(editor.focusNode.hasPrimaryFocus, true);
        await tester.sendKeyEvent(back);
        expect(editor.focusNode.hasPrimaryFocus, true);
        resize(() => width = 700);
        model.setValue(['c', 'a']);
        await tester.pumpAndSettle();
        expect(find.text('Charleston Harbor').hitTestable(), findsOneWidget);
        await tester.sendKeyEvent(back);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.delete);
        await tester.pumpAndSettle();
        expect(model.selected, ['c']);
      },
    );
  }

  testWidgets(
    'custom value content follows committed chips and refreshed labels',
    (tester) async {
      final c = ComboboxController(
        const [SelectOption('a', 'Alpha'), SelectOption('b', 'Beta')],
        multiple: true,
        initial: ['b', 'a'],
      );
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff333333),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => SdkCombobox(
              label: 'Recipients',
              controller: c,
              maxLabels: 1,
              valueBuilder: (value) => Text('Selection: ${value.label}'),
            ),
          ),
        ),
      );
      expect(find.text('Selection: Beta and 1 more'), findsOneWidget);
      c.replaceOptions(const [SelectOption('b', 'Bravo')]);
      await tester.pump();
      expect(find.text('Selection: Bravo and 1 more'), findsOneWidget);
      c.remove('b');
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.text('Selection: Alpha'), findsOneWidget);
    },
  );

  testWidgets(
    'a named chip group exposes each selected value and remove action',
    (tester) async {
      final c = ComboboxController(
        const [SelectOption('a', 'Alpha')],
        multiple: true,
        initial: ['a'],
      );
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff333333),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => SdkCombobox(
              label: 'Recipients',
              chipsLabel: 'Selected recipients',
              controller: c,
            ),
          ),
        ),
      );
      expect(find.bySemanticsLabel('Selected recipients'), findsOneWidget);
      expect(find.bySemanticsLabel('Alpha'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Remove Alpha')), findsOneWidget);
    },
  );

  testWidgets(
    'opening and programmatic highlights scroll inside the option list',
    (tester) async {
      final c = ComboboxController(
        [for (var i = 0; i < 100; i++) SelectOption('$i', 'Option $i')],
        initial: ['95'],
        autoHighlightMode: ComboboxAutoHighlight.selected,
      );
      final outer = ScrollController();
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff222222),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => SingleChildScrollView(
              controller: outer,
              child: Column(
                children: [
                  const SizedBox(height: 100),
                  SizedBox(
                    width: 250,
                    child: SdkCombobox(
                      label: 'City',
                      controller: c,
                      optionBuilder: (row, _, _) =>
                          SizedBox(height: 28, child: Text(row.label)),
                    ),
                  ),
                  const SizedBox(height: 1200),
                ],
              ),
            ),
          ),
        ),
      );
      final field = find.byType(EditableText);
      await tester.showKeyboard(field);
      c.show();
      await tester.pumpAndSettle();
      final target = find.text('Option 95').last;
      final list = find
          .ancestor(of: target, matching: find.byType(SingleChildScrollView))
          .first;
      void expectVisible(Finder item) {
        final row = tester.getRect(item), box = tester.getRect(list);
        expect(row.top, greaterThanOrEqualTo(box.top - 1));
        expect(row.bottom, lessThanOrEqualTo(box.bottom + 1));
        expect(outer.offset, 0);
        expect(
          tester.widget<EditableText>(field).focusNode.hasPrimaryFocus,
          true,
        );
      }

      expectVisible(target);
      c.highlight('2');
      await tester.pumpAndSettle();
      expectVisible(find.text('Option 2'));
      final y = tester.getTopLeft(find.text('Option 2')).dy;
      c.highlight('3');
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('Option 2')).dy, y);
      await tester.pumpWidget(const SizedBox());
      outer.dispose();
    },
  );

  for (final modal in [false, true]) {
    testWidgets(
      'a removed chip is announced in the active semantics tree (modal=$modal)',
      (tester) async {
        final c = ComboboxController(
          const [SelectOption('a', 'Alpha'), SelectOption('b', 'Beta')],
          multiple: true,
          initial: ['a', 'b'],
        );
        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xff222222),
            onGenerateRoute: (_) => PageRouteBuilder<void>(
              pageBuilder: (_, _, _) => Align(
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: 250,
                  child: SdkCombobox(
                    label: 'City',
                    controller: c,
                    presentation: modal
                        ? PopupPresentation.sheet
                        : PopupPresentation.popover,
                    removalAnnouncement: modal
                        ? (label) => 'Removed city $label'
                        : null,
                  ),
                ),
              ),
            ),
          ),
        );
        c.show();
        await tester.pumpAndSettle();
        final field = find.byType(EditableText).last;
        await tester.showKeyboard(field);
        await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
        await tester.pump(const Duration(milliseconds: 150));
        await tester.pump();
        expect(c.selected, ['a']);
        expect(
          find.bySemanticsLabel(modal ? 'Removed city Beta' : 'Beta removed'),
          findsOneWidget,
        );
      },
    );
  }

  for (final rtl in [true, false]) {
    testWidgets('caret and arrows navigate selected chips (rtl=$rtl)', (
      tester,
    ) async {
      final c = ComboboxController(
        const [SelectOption('a', 'Alpha'), SelectOption('b', 'Beta')],
        multiple: true,
        initial: ['a', 'b'],
        initialQuery: 'ab',
      );
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff222222),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => Directionality(
              textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
              child: Align(
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: 250,
                  child: SdkCombobox(label: 'City', controller: c),
                ),
              ),
            ),
          ),
        ),
      );
      final field = find.byType(EditableText);
      await tester.showKeyboard(field);
      final editor = tester.widget<EditableText>(field);
      c.show();
      await tester.pumpAndSettle();
      final back = rtl
          ? LogicalKeyboardKey.arrowRight
          : LogicalKeyboardKey.arrowLeft;
      final forward = rtl
          ? LogicalKeyboardKey.arrowLeft
          : LogicalKeyboardKey.arrowRight;
      Future<void> press(LogicalKeyboardKey key) async {
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
      }

      editor.controller.selection = const TextSelection(
        baseOffset: 0,
        extentOffset: 1,
      );
      await press(back);
      expect(editor.focusNode.hasPrimaryFocus, true);
      editor.controller.selection = const TextSelection.collapsed(offset: 0);
      await press(back);
      expect(editor.focusNode.hasPrimaryFocus, false);
      expect(c.isOpen, true);
      await press(back);
      await press(LogicalKeyboardKey.delete);
      expect(c.selected, ['b']);
      await press(forward);
      expect(editor.focusNode.hasPrimaryFocus, true);
      await press(back);
      await press(LogicalKeyboardKey.escape);
      expect(editor.focusNode.hasPrimaryFocus, true);
      expect(c.isOpen, true);
      await press(back);
      await press(LogicalKeyboardKey.backspace);
      expect(c.selected, isEmpty);
      expect(editor.focusNode.hasPrimaryFocus, true);
    });
  }

  testWidgets(
    'opening highlights the selection before arrow navigation and Enter',
    (tester) async {
      final c = ComboboxController(
        const [SelectOption('a', 'Alpha'), SelectOption('b', 'Beta')],
        initial: ['b'],
        autoHighlightMode: ComboboxAutoHighlight.selected,
      );
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff222222),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 250,
                child: SdkCombobox(
                  label: 'City',
                  controller: c,
                  optionBuilder: (o, selected, active) =>
                      Text(active ? 'Active ${o.label}' : o.label),
                ),
              ),
            ),
          ),
        ),
      );
      final field = find.byType(EditableText);
      await tester.showKeyboard(field);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(find.text('Active Beta'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(find.text('Active Alpha'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(tester.widget<EditableText>(field).controller.text, 'Alpha');
      expect(c.isOpen, false);
    },
  );

  testWidgets('Escape restores the deleted selection in the editor and form', (
    tester,
  ) async {
    final c = ComboboxController(
      const [SelectOption('a', 'Alpha')],
      initial: ['a'],
    );
    final form = GlobalKey<FormState>();
    Object? saved;
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xff222222),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => Form(
            key: form,
            child: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 250,
                child: SdkCombobox(
                  label: 'City',
                  controller: c,
                  onSaved: (value) => saved = value,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final field = find.byType(EditableText);
    await tester.enterText(field, '');
    await tester.pumpAndSettle();
    form.currentState!.save();
    expect(saved, isNull);
    expect(c.selected, isEmpty);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    form.currentState!.save();
    expect(saved, 'a');
    expect(tester.widget<EditableText>(field).controller.text, 'Alpha');
  });
  for (final autocomplete in [true, false]) {
    testWidgets(
      'clear button keeps the editor focused and mounted (autocomplete=$autocomplete)',
      (tester) async {
        final reasons = <SuggestionReason>[];
        void onQuery(QueryChange<SuggestionReason> event) =>
            reasons.add(event.reason);
        const rows = [SelectOption('a', 'Alpha')];
        final c = autocomplete
            ? AutocompleteController(
                rows,
                initial: 'Alpha',
                onQueryChange: onQuery,
              )
            : ComboboxController(rows, initial: ['a'], onQueryChange: onQuery);
        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xff222222),
            onGenerateRoute: (_) => PageRouteBuilder<void>(
              pageBuilder: (_, _, _) => Align(
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: 250,
                  child: SdkCombobox(
                    label: 'City',
                    clearLabel: 'Clear city',
                    controller: c,
                    keepClearMounted: autocomplete,
                  ),
                ),
              ),
            ),
          ),
        );
        final button = find.text('Clear city');
        final editor = tester.widget<EditableText>(find.byType(EditableText));
        await tester.tap(find.byType(EditableText));
        await tester.pumpAndSettle();
        expect(c.isOpen, true);
        await tester.tap(button, kind: PointerDeviceKind.mouse);
        await tester.pumpAndSettle();
        expect(editor.focusNode.hasPrimaryFocus, true);
        expect(c.isOpen, true);
        expect(c.hasValue, false);
        expect(editor.controller.text, isEmpty);
        expect(reasons, [SuggestionReason.clearPress]);
        expect(button, autocomplete ? findsOneWidget : findsNothing);
      },
    );
  }
  for (final autocomplete in [true, false]) {
    testWidgets(
      'adjacent trigger retains editor focus (autocomplete=$autocomplete)',
      (tester) async {
        final requests = <SuggestionReason>[];
        var veto = true;
        void onOpen(ValueChange<bool, SuggestionReason> event) {
          requests.add(event.reason);
          if (veto) event.cancel();
        }

        const items = [SelectOption('a', 'Alpha'), SelectOption('b', 'Beta')];
        final c = autocomplete
            ? AutocompleteController(
                items,
                openOnFocus: true,
                onOpenChange: onOpen,
              )
            : ComboboxController(items, onOpenChange: onOpen);
        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xff222222),
            onGenerateRoute: (_) => PageRouteBuilder<void>(
              pageBuilder: (_, _, _) => Align(
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: 250,
                  child: SdkCombobox(
                    label: 'City',
                    triggerLabel: 'Show cities',
                    controller: c,
                  ),
                ),
              ),
            ),
          ),
        );
        final button = find.text('Show cities');
        final editor = tester
            .widget<EditableText>(find.byType(EditableText))
            .focusNode;
        await tester.tap(button);
        await tester.pumpAndSettle();
        expect(editor.hasPrimaryFocus, true);
        expect(c.isOpen, false);
        expect(requests, [SuggestionReason.triggerPress]);
        veto = false;
        if (autocomplete) {
          await tester.tap(button);
        } else {
          final focus = tester
              .widget<FocusableActionDetector>(
                find.ancestor(
                  of: button,
                  matching: find.byType(FocusableActionDetector),
                ),
              )
              .focusNode!;
          expect(focus.skipTraversal, true);
          focus.requestFocus();
          await tester.pump();
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
        }
        await tester.pumpAndSettle();
        expect(c.isOpen, true);
        expect(editor.hasPrimaryFocus, true);
        if (!autocomplete) expect(c.active, 'b');
        await tester.tap(button);
        await tester.pumpAndSettle();
        expect(c.isOpen, false);
        expect(editor.hasPrimaryFocus, true);
        expect(requests, List.filled(3, SuggestionReason.triggerPress));
      },
    );
  }
  testWidgets('inline typing selects the suffix in the text editor', (
    tester,
  ) async {
    final c = AutocompleteController(const [
      SelectOption('one', 'Bravo'),
      SelectOption('two', 'Brisk'),
    ], inlineComplete: true);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xff222222),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 250,
              child: SdkAutocomplete(label: 'Search', controller: c),
            ),
          ),
        ),
      ),
    );
    final field = find.byType(EditableText);
    await tester.showKeyboard(field);
    void edit(String text) => tester.testTextInput.updateEditingValue(
      TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      ),
    );
    edit('br');
    await tester.pumpAndSettle();
    final editor = tester.widget<EditableText>(field).controller;
    expect(editor.text, 'bravo');
    expect(
      editor.selection,
      const TextSelection(baseOffset: 2, extentOffset: 5),
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer();
    await mouse.moveTo(tester.getCenter(find.text('Brisk')));
    await tester.pump();
    expect(c.active, 'two');
    expect(editor.text, 'bravo');
    expect(
      editor.selection,
      const TextSelection(baseOffset: 2, extentOffset: 5),
    );
    await mouse.moveTo(tester.getCenter(find.text('Bravo')));
    await mouse.removePointer();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(editor.text, 'Brisk');
    expect(
      editor.selection,
      const TextSelection(baseOffset: 2, extentOffset: 5),
    );
    edit('br');
    await tester.pump();
    expect(editor.text, 'br');
    edit('bri');
    await tester.pump();
    expect(editor.text, 'brisk');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(editor.text, 'bri');
  });

  for (final presentation in [
    PopupPresentation.sheet,
    PopupPresentation.popover,
  ]) {
    testWidgets(
      'modal ${presentation.name} transfers editing focus and returns it after selection',
      (tester) async {
        final c = AutocompleteController(
          const [SelectOption('b', 'Bravo')],
          openOnFocus: true,
          autoHighlight: true,
        );
        final registry = ObservationRegistry();
        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xff222222),
            onGenerateRoute: (_) => PageRouteBuilder<void>(
              pageBuilder: (_, __, ___) => Align(
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: 240,
                  child: SdkObservationScope(
                    registry: registry,
                    child: SdkAutocomplete(
                      placeholder: 'Type a letter',
                      label: 'Search',
                      controller: c,
                      presentation: presentation,
                      modality: PopupModality.modal,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Type a letter'), findsOneWidget);
        expect(registry.snapshot().single.placeholder, 'Type a letter');
        final original = tester
            .widget<EditableText>(find.byType(EditableText))
            .focusNode;
        original.requestFocus();
        await tester.pumpAndSettle();
        expect(find.byType(ModalBarrier), findsWidgets);
        expect(find.byType(EditableText), findsNWidgets(2));
        expect(find.text('Type a letter'), findsNWidgets(2));
        final sheet = find.byWidgetPredicate(
          (w) => w is EditableText && w.focusNode != original,
        );
        expect(tester.widget<EditableText>(sheet).focusNode.hasFocus, true);
        await tester.enterText(sheet, 'Br');
        await tester.pumpAndSettle();
        expect(find.text('Type a letter'), findsNothing);
        expect(registry.snapshot().single.placeholder, isNull);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(c.isOpen, false);
        expect(c.query, 'Bravo');
        expect(original.hasFocus, true);
      },
    );
  }
  testWidgets(
    'filter in the editable field and commit a highlighted suggestion',
    (tester) async {
      final c = ComboboxController(const [
        SelectOption('a', 'Alpha'),
        SelectOption('b', 'Bravo'),
      ], autoHighlight: true);
      final form = GlobalKey<FormState>();
      Object? saved;
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff222222),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, __, ___) => Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 260,
                child: Form(
                  key: form,
                  child: SdkCombobox(
                    label: 'Letters',
                    controller: c,
                    required: true,
                    onSaved: (v) => saved = v,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(form.currentState!.validate(), isFalse);
      await tester.enterText(find.byType(EditableText), 'br');
      await tester.pumpAndSettle();
      expect(c.isOpen, true);
      expect(find.text('Bravo'), findsOneWidget);
      expect(find.text('Alpha'), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(c.selected, ['b']);
      expect(c.isOpen, false);
      expect(
        tester.widget<EditableText>(find.byType(EditableText)).controller.text,
        'Bravo',
      );
      expect(form.currentState!.validate(), isTrue);
      form.currentState!.save();
      expect(saved, 'b');
      form.currentState!.reset();
      await tester.pump();
      expect(c.selected, isEmpty);
      expect(form.currentState!.validate(), isFalse);
    },
  );
}
