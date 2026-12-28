import 'dart:async';

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets(
    'a currency editor reads and writes the requested numbering system',
    (tester) async {
      final c = NumberInputController(
        initial: 12,
        step: .5,
        locale: 'en-u-nu-arab',
        formatOptions: const NumberInputFormat(
          style: NumberInputStyle.currency,
          currency: 'USD',
        ),
      );
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff333333),
          builder: (_, _) => SdkNumberInput(label: 'Price', controller: c),
        ),
      );
      final field = find.byType(EditableText);
      expect(tester.widget<EditableText>(field).controller.text, '١٢٫٠٠ \$');
      await tester.enterText(field, '٢٥٫٥');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(c.formValue, '25.5');
      expect(tester.widget<EditableText>(field).controller.text, '٢٥٫٥٠ \$');
    },
  );

  testWidgets(
    'a localized unit editor accepts a pasted label and commits its numeric value',
    (tester) async {
      final controller = NumberInputController(
        initial: 88,
        locale: 'de',
        step: .5,
        formatOptions: const NumberInputFormat(
          style: NumberInputStyle.unit,
          unit: 'kilometer-per-hour',
        ),
      );
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff333333),
          builder: (_, _) => Center(
            child: SdkNumberInput(label: 'Speed', controller: controller),
          ),
        ),
      );
      final editor = find.byType(EditableText);
      expect(tester.widget<EditableText>(editor).controller.text, '88 km/h');
      await tester.enterText(editor, '120,5 km/h');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(controller.value, 120.5);
      expect(controller.formValue, '120.5');
      expect(tester.widget<EditableText>(editor).controller.text, '120,5 km/h');
    },
  );

  testWidgets(
    'restart restores a numeric or empty value into a new localized editor',
    (tester) async {
      final reasons = <NumberInputReason>[];
      NumberInputController controller({bool controlled = false}) =>
          NumberInputController(
            initial: 1,
            step: .25,
            locale: 'de',
            controlled: controlled,
            onChange: (e) => reasons.add(e.reason),
          );
      var c = controller();
      await tester.pumpWidget(
        WidgetsApp(
          restorationScopeId: 'app',
          color: const Color(0xff333333),
          builder: (_, _) => SdkNumberInput(
            restorationId: 'quantity',
            label: 'Quantity',
            controller: c,
          ),
        ),
      );
      expect(reasons, isEmpty);
      c.setValue(2.5);
      await tester.pump();
      c = controller();
      await tester.restartAndRestore();
      expect(c.value, 2.5);
      expect(
        tester.widget<EditableText>(find.byType(EditableText)).controller.text,
        '2,5',
      );
      expect(reasons.last, NumberInputReason.restore);
      c.setValue(null);
      await tester.pump();
      c = controller();
      await tester.restartAndRestore();
      expect(c.value, isNull);
      expect(c.text, '');
      c.setValue(3.5);
      await tester.pump();
      c = controller(controlled: true);
      reasons.clear();
      await tester.restartAndRestore();
      expect(reasons, [NumberInputReason.restore]);
      expect(c.value, 1);
      expect(c.text, '1');
    },
  );

  testWidgets(
    'a scrub outside the field set follows its editor across disable, enable and unmount',
    (tester) async {
      final c = NumberInputController(initial: 2);
      var locked = true, showEditor = true;
      late StateSetter update;
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff333333),
          builder: (_, _) => StatefulBuilder(
            builder: (_, setState) {
              update = setState;
              return Column(
                children: [
                  if (showEditor)
                    SdkFieldSet(
                      legend: 'Group',
                      disabled: locked,
                      children: [
                        SdkNumberInput(controller: c, label: 'Quantity'),
                      ],
                    ),
                  SdkNumberScrubArea(controller: c, child: const Text('Drag')),
                ],
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(c.isDisabled, true);
      await tester.drag(find.text('Drag'), const Offset(12, 0));
      expect(c.value, 2);
      update(() => locked = false);
      await tester.pumpAndSettle();
      await tester.drag(find.text('Drag'), const Offset(12, 0));
      expect(c.value, 8);
      update(() => locked = true);
      await tester.pumpAndSettle();
      update(() => showEditor = false);
      await tester.pumpAndSettle();
      expect(c.isDisabled, false);
      expect(c.stepBy(1), true);
    },
  );

  testWidgets(
    'a controlled field commits a tap on a step button its owner passes back later',
    (tester) async {
      final commits = <(double?, NumberInputReason)>[];
      late final NumberInputController c;
      c = NumberInputController(
        initial: 5,
        controlled: true,
        // The owner takes the value on its next update, after the press.
        onChange: (change) =>
            scheduleMicrotask(() => c.syncValue(change.value)),
        onCommit: (value, reason) => commits.add((value, reason)),
      );
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff333333),
          builder: (_, _) => Center(
            child: SdkNumberInput(controller: c, label: 'Amount'),
          ),
        ),
      );
      await tester.tap(find.text('+'));
      await tester.pump();
      expect(c.value, 6);
      expect(commits, [(6, NumberInputReason.incrementPress)]);
    },
  );

  testWidgets('fine yen steps stay visible in the currency editor', (
    tester,
  ) async {
    final c = NumberInputController(
      initial: 100,
      formatOptions: const NumberInputFormat(
        style: NumberInputStyle.currency,
        currency: 'JPY',
      ),
    );
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xff333333),
        builder: (_, _) => Center(
          child: SdkNumberInput(controller: c, label: 'Amount'),
        ),
      ),
    );
    final editor = find.byType(EditableText);
    await tester.showKeyboard(editor);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pump();
    expect(c.value, 100.2);
    expect(tester.widget<EditableText>(editor).controller.text, '¥100.2');
  });

  testWidgets(
    'the editor reads its surrounding locale and keeps unfinished text across locale changes',
    (tester) async {
      final c = NumberInputController(initial: 1234.5, step: 0.1);
      late StateSetter update;
      var language = 'de';
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff333333),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (context, _, _) => StatefulBuilder(
              builder: (_, setState) {
                update = setState;
                return Localizations.override(
                  context: context,
                  locale: Locale(language),
                  child: Center(
                    child: SdkNumberInput(controller: c, label: 'Quantity'),
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final editor = find.byType(EditableText);
      String text() => tester.widget<EditableText>(editor).controller.text;
      expect(text(), '1.234,5');
      await tester.enterText(editor, '02,50');
      expect(c.value, 2.5);
      update(() => language = 'fr');
      await tester.pumpAndSettle();
      expect(text(), '02,50');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(text(), '2,5');
      update(() => language = 'en');
      await tester.pumpAndSettle();
      expect(text(), '2.5');
    },
  );

  testWidgets(
    'a small scrub can step and focus while a three-pixel drag only steps',
    (tester) async {
      final c = NumberInputController(initial: 0);
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff333333),
          builder: (_, _) => Center(
            child: SdkNumberInput(
              controller: c,
              label: 'Quantity',
              scrubLabel: 'Drag',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final start = tester.getCenter(find.text('Drag'));
      for (final dx in [2.0, 3.0]) {
        final gesture = await tester.startGesture(start);
        await gesture.moveTo(start + Offset(dx, 0));
        await gesture.up();
        await tester.pump();
        expect(c.focusRequest, 1);
      }
      expect(c.value, 2);
    },
  );
  testWidgets(
    'candidate arrows preserve the provisional number and ending composition alone accepts it',
    (tester) async {
      final changes = <double?>[];
      final c = NumberInputController(
        initial: 4,
        onChange: (event) => changes.add(event.value),
      );
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff333333),
          builder: (_, _) => Center(
            child: SdkNumberInput(controller: c, label: 'Quantity'),
          ),
        ),
      );
      await tester.showKeyboard(find.byType(EditableText));
      const draft = TextEditingValue(
        text: '２',
        selection: TextSelection.collapsed(offset: 1),
        composing: TextRange(start: 0, end: 1),
      );
      tester.testTextInput.updateEditingValue(draft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      expect(c.value, 4);
      expect(changes, isEmpty);
      tester.testTextInput.updateEditingValue(
        draft.copyWith(composing: TextRange.empty),
      );
      await tester.pump();
      expect(c.value, 2);
      expect(changes, [2]);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      expect(c.value, 3);
    },
  );
  testWidgets('form reset saves the value accepted by the controlled owner', (
    tester,
  ) async {
    final form = GlobalKey<FormState>();
    late final NumberInputController amount;
    var accept = false;
    amount = NumberInputController(
      initial: 7,
      defaultValue: 2.5,
      controlled: true,
      onChange: (event) {
        if (accept) amount.syncValue(event.value);
      },
    );
    double? saved;
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xff333333),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => Center(
            child: Form(
              key: form,
              child: SdkNumberInput(
                controller: amount,
                label: 'Amount',
                onSaved: (v) => saved = v,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final approved in [false, true]) {
      accept = approved;
      form.currentState!.reset();
      await tester.pump();
      form.currentState!.save();
      expect(saved, approved ? 2.5 : 7);
      expect(
        tester.widget<EditableText>(find.byType(EditableText)).controller.text,
        approved ? '2.5' : '7',
      );
    }
  });

  testWidgets(
    'the editor accepts localized IME digits and rejects grouping inside a fraction',
    (tester) async {
      final c = NumberInputController(initial: 0, step: 0.1);
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff333333),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => Center(
              child: SdkNumberInput(controller: c, label: 'Quantity'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final editor = find.byType(EditableText);
      await tester.enterText(editor, '－１２．５');
      expect(c.value, -12.5);
      await tester.enterText(editor, '1.2,5');
      expect(c.value, -12.5);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(c.text, '-12.5');
    },
  );

  testWidgets(
    'the editor requests a keyboard that can enter signed decimals',
    (tester) async {
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff333333),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => Center(
              child: SdkNumberInput(
                controller: NumberInputController(step: 0.25),
                label: 'Offset',
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final editor = tester.widget<EditableText>(find.byType(EditableText));
      expect(
        editor.keyboardType,
        defaultTargetPlatform == TargetPlatform.iOS
            ? TextInputType.text
            : const TextInputType.numberWithOptions(
                signed: true,
                decimal: true,
              ),
      );
    },
    variant: TargetPlatformVariant({
      TargetPlatform.iOS,
      TargetPlatform.android,
    }),
  );
  testWidgets(
    'disabling one stepper during a press leaves keyboard editor steps available',
    (tester) async {
      final c = NumberInputController(initial: 4, min: 0, max: 10);
      final blocked = ValueNotifier(false);
      addTearDown(blocked.dispose);
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff333333),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => Center(
              child: ValueListenableBuilder<bool>(
                valueListenable: blocked,
                builder: (_, v, _) => SdkNumberInput(
                  controller: c,
                  label: 'Quantity',
                  incrementDisabled: v,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final plus = find.text('+');
      final mouse = await tester.startGesture(
        tester.getCenter(plus),
        kind: PointerDeviceKind.mouse,
      );
      expect(c.value, 5);
      blocked.value = true;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await mouse.up();
      expect(c.value, 5);
      await tester.tap(plus);
      expect(c.value, 5);
      await tester.tap(find.text('−'));
      expect(c.value, 4);
      c.focus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      expect(c.value, 5);
    },
  );
  testWidgets(
    'stepper press distinguishes mouse, pen, touch and keyboard and pauses outside',
    (tester) async {
      final commits = <double?>[], sources = <ChangeSource>[];
      final c = NumberInputController(
        initial: 0,
        onCommit: (value, _) => commits.add(value),
        onChange: (_) => sources.add(currentChangeSource),
      );
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff333333),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => Center(
              child: SdkNumberInput(controller: c, label: 'Quantity'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final plus = find.text('+'), point = tester.getCenter(plus);
      final editor = tester
          .widget<EditableText>(find.byType(EditableText))
          .focusNode;
      final touch = await tester.startGesture(point);
      expect(c.value, 0);
      await touch.up();
      expect(c.value, 1);
      expect(commits, [1]);
      expect(editor.hasFocus, false);
      final pen = await tester.startGesture(
        point,
        kind: PointerDeviceKind.stylus,
      );
      await tester.pump(const Duration(milliseconds: 399));
      expect(c.value, 1);
      await tester.pump(const Duration(milliseconds: 1));
      expect(c.value, 2);
      await pen.up();
      expect(commits, [1, 2]);
      final canceled = await tester.startGesture(point);
      await canceled.cancel();
      expect(c.value, 2);
      final mouse = await tester.startGesture(
        point,
        kind: PointerDeviceKind.mouse,
      );
      expect(c.value, 3);
      await tester.pump();
      expect(editor.hasFocus, true);
      await mouse.moveBy(const Offset(0, 100));
      await tester.pump(const Duration(milliseconds: 460));
      expect(c.value, 3);
      await mouse.moveTo(point);
      await tester.pump(const Duration(milliseconds: 60));
      expect(c.value, 4);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump(const Duration(milliseconds: 250));
      await mouse.up();
      expect(commits, [1, 2, 4]);
      Focus.of(tester.element(plus)).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(commits, [1, 2, 4, 5]);
      expect(sources, [
        ChangeSource.touch,
        ChangeSource.pen,
        ChangeSource.mouse,
        ChangeSource.mouse,
        ChangeSource.keyboard,
      ]);
    },
  );

  testWidgets(
    'backgrounding the app ends a held stepper and commits its last value',
    (tester) async {
      final commits = <double?>[];
      final c = NumberInputController(
        initial: 1,
        onCommit: (value, _) => commits.add(value),
      );
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff333333),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => Center(
              child: SdkNumberInput(controller: c, label: 'Quantity'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final mouse = await tester.startGesture(
        tester.getCenter(find.text('+')),
        kind: PointerDeviceKind.mouse,
      );
      expect(c.value, 2);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump(const Duration(seconds: 1));
      expect(commits, [2]);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await mouse.up();
      expect(c.value, 2);
    },
  );
  testWidgets('scrolling from a touch stepper cancels the pending tap', (
    tester,
  ) async {
    final c = NumberInputController(initial: 2);
    final scroll = ScrollController();
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xff333333),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => SingleChildScrollView(
            controller: scroll,
            child: Column(
              children: [
                const SizedBox(height: 150),
                SdkNumberInput(controller: c, label: 'Quantity'),
                const SizedBox(height: 900),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.text('+'), const Offset(0, -100));
    await tester.pumpAndSettle();
    expect(scroll.offset, greaterThan(0));
    expect(c.value, 2);
  });
  testWidgets(
    'external scrub handle updates editor and forms save, reset and validate',
    (tester) async {
      final c = NumberInputController(initial: 2);
      final form = GlobalKey<FormState>();
      double? saved;
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff222222),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, __, ___) => Center(
              child: Form(
                key: form,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SdkNumberInput(
                      controller: c,
                      label: 'Amount',
                      required: true,
                      onSaved: (v) => saved = v,
                    ),
                    SdkNumberScrubArea(
                      controller: c,
                      pixelsPerStep: 4,
                      child: const Text('External'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.drag(find.text('External'), const Offset(16, 0));
      await tester.pump();
      expect(c.value, 6);
      form.currentState!.save();
      expect(saved, 6);
      form.currentState!.reset();
      await tester.pump();
      expect(c.value, 2);
      c.setValue(null);
      await tester.pump();
      expect(form.currentState!.validate(), false);
      await tester.pump();
      expect(find.text('Enter a number.'), findsOneWidget);
    },
  );
  testWidgets('typed drafts and repeated steps commit through native editor', (
    tester,
  ) async {
    final commits = <double?>[];
    final c = NumberInputController(
      initial: 5,
      min: 0,
      max: 10,
      onCommit: (value, _) => commits.add(value),
    );
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, __, ___) => Center(
            child: SdkNumberInput(controller: c, label: 'Quantity'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText), '25');
    await tester.pump();
    expect(c.text, '25');
    expect(c.value, 5);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(c.text, '10');
    expect(commits, [10]);
    c.focus();
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(c.value, 9);
    expect(commits, [10, 9]);
    await tester.tap(find.text('−'));
    await tester.pumpAndSettle();
    expect(c.value, 8);
    expect(commits, [10, 9, 8]);
  });

  testWidgets('a focused field drops its group separators around the caret', (
    tester,
  ) async {
    final c = NumberInputController(initial: 1234567);
    var shown = true;
    late StateSetter update;
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xff333333),
        builder: (_, _) => StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return shown
                ? SdkNumberInput(label: 'Amount', controller: c)
                : const SizedBox();
          },
        ),
      ),
    );
    final field = tester.widget<EditableText>(find.byType(EditableText));
    final editor = field.controller;
    expect(editor.text, '1,234,567');
    editor.selection = const TextSelection.collapsed(offset: 5);
    field.focusNode.requestFocus();
    await tester.pump();
    expect(editor.text, '1234567');
    if (defaultTargetPlatform == TargetPlatform.android) {
      expect(editor.selection.baseOffset, 4);
    }
    await tester.enterText(find.byType(EditableText), '12345670');
    expect(c.value, 12345670);
    field.focusNode.unfocus();
    await tester.pump();
    expect(editor.text, '12,345,670');

    c.focus();
    await tester.pump();
    expect(editor.text, '12345670');
    expect(
      editor.selection,
      const TextSelection(baseOffset: 0, extentOffset: 8),
    );
    update(() => shown = false);
    await tester.pumpAndSettle();
    expect(c.text, '12,345,670');
  });
}
