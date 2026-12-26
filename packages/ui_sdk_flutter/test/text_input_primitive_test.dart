import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets(
    'an authored password field edits, toggles and follows its field set',
    (tester) async {
      final locked = ValueNotifier(false);
      final text = TextEditingController();
      late TextInputApi api;
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => ValueListenableBuilder<bool>(
              valueListenable: locked,
              builder: (_, disabled, _) => SdkFieldSet(
                legend: 'Account',
                disabled: disabled,
                children: [
                  SdkPrimitive(
                    definition: passwordInputPrimitive,
                    options: const SdkInputOptions.declarative(),
                    builder: (instance) {
                      api = instance.api;
                      final parts = instance.parts;
                      final control = parts.control.resolve(null);
                      final toggle = parts.toggle.resolve(null);
                      if (text.text != control.value) text.text = control.value;
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SdkPrimitivePart(
                            slot: 'control',
                            builder: (_) => SizedBox(
                              width: 200,
                              child: EditableText(
                                controller: text,
                                focusNode: FocusNode(),
                                obscureText: control.type == 'password',
                                readOnly: control.disabled,
                                style: const TextStyle(),
                                cursorColor: const Color(0xff000000),
                                backgroundCursorColor: const Color(0xff000000),
                                onChanged: (value) => control.edit(value),
                              ),
                            ),
                          ),
                          SdkPrimitivePart(
                            slot: 'toggle',
                            builder: (_) => GestureDetector(
                              onTap: toggle.press,
                              child: Text(toggle.visible ? 'Hide' : 'Show'),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.enterText(find.byType(EditableText), 'hunter2');
      await tester.pump();
      expect(api.value, 'hunter2');
      EditableText editor() => tester.widget(find.byType(EditableText));
      expect(editor().obscureText, isTrue);
      await tester.tap(find.text('Show'));
      await tester.pump();
      expect(editor().obscureText, isFalse);

      locked.value = true;
      await tester.pump();
      await tester.pump();
      expect(api.disabled, isTrue);
      expect(editor().readOnly, isTrue);
      expect(api.setValue('x'), isFalse);
    },
  );

  testWidgets('a text field that a modal covers while a person decides '
      'keeps its text', (tester) async {
    final registry = ObservationRegistry();
    final marked = InputController(), plain = InputController();
    final dialog = DialogController<void, void>();
    final popover = PopoverController<void, void>();
    final questions = ConfirmQueue<ConfirmOptions>();
    Widget field(String label, InputController controller, {String? confirm}) =>
        SdkPrimitive(
          definition: inputPrimitive,
          options: SdkInputOptions(controller: controller),
          observationLabel: label,
          confirm: confirm,
          builder: (_) => const SizedBox.shrink(),
        );
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      SdkObservationScope(
        registry: registry,
        child: WidgetsApp(
          navigatorKey: navigator,
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => SdkConfirmHost(
              queue: questions,
              child: Column(
                children: [
                  field('Marked', marked, confirm: 'Sure?'),
                  field('Plain', plain),
                  SdkDialog<void, void>(
                    title: 'Other',
                    controller: dialog,
                    content: (_) => const Text('Something else'),
                  ),
                  SdkPopover<void, void>(
                    controller: popover,
                    trigger: 'More',
                    label: 'More',
                    modal: true,
                    content: (_) => const Text('Inside'),
                  ),
                  SizedBox(
                    height: 10,
                    // Its own navigator, under the same modals.
                    child: Navigator(
                      onGenerateRoute: (_) => PageRouteBuilder<void>(
                        pageBuilder: (_, _, _) =>
                            field('Nested', marked, confirm: 'Sure?'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    Future<AgentStatus> set(
      String label,
      Future<bool> Function() allow, {
      String? answer,
    }) async {
      AgentStatus? status;
      unawaited(
        registry
            .act([
              AgentStep(label, 'setValue', const ['new']),
            ], allow: (_, _) => allow())
            .then((result) => status = result.status),
      );
      for (var i = 0; i < 400 && status == null; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        if (i == 10 && answer != null) await tester.tap(find.text(answer));
        // The wait for a covering modal ends by the clock.
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)),
        );
      }
      return status!;
    }

    Future<bool> Function() opening(void Function() open) => () async {
      open();
      await Future<void>.delayed(const Duration(milliseconds: 100));
      return true;
    };

    void openDialog() => unawaited(dialog.open());
    void openPopover() => unawaited(popover.open());
    void pushRoute() => unawaited(
      navigator.currentState!.push(
        RawDialogRoute<void>(pageBuilder: (_, _, _) => const Text('Route')),
      ),
    );
    expect(await set('Marked', opening(openDialog)), AgentStatus.covered);
    dialog.close();
    await tester.pumpAndSettle();
    expect(await set('Marked', opening(openPopover)), AgentStatus.covered);
    popover.close();
    await tester.pumpAndSettle();
    expect(await set('Nested', opening(pushRoute)), AgentStatus.covered);
    navigator.currentState!.pop();
    await tester.pumpAndSettle();
    expect(marked.value, '');

    expect(await set('Plain', opening(openDialog)), AgentStatus.covered);
    dialog.close();
    await tester.pumpAndSettle();
    expect(plain.value, '');
    expect(await set('Plain', () async => true), AgentStatus.completed);
    expect(plain.value, 'new');

    // The dialog that asks doesn't count once a person answered.
    expect(
      await set(
        'Marked',
        () => questions(const ConfirmOptions('Go?')),
        answer: 'Continue',
      ),
      AgentStatus.completed,
    );
    expect(marked.value, 'new');
  });
}
