import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets(
    'a controlled checkbox retains its committed value while a reset awaits its owner',
    (tester) async {
      final form = GlobalKey<FormState>();
      var current = CheckState.checked;
      var accept = false;
      final requests = <CheckState>[];
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: StatefulBuilder(
            builder: (_, rebuild) => Form(
              key: form,
              child: SdkCheckbox(
                value: current,
                defaultValue: CheckState.unchecked,
                child: const Text('Consent'),
                onChanged: (next) {
                  requests.add(next);
                  if (accept) rebuild(() => current = next);
                },
              ),
            ),
          ),
        ),
      );
      final field = tester.state<FormFieldState<CheckState>>(
        find.byWidgetPredicate((w) => w is FormField<CheckState>),
      );
      expect(field.value, CheckState.checked);
      form.currentState!.reset();
      await tester.pump();
      expect(field.value, CheckState.checked);
      expect(field.hasInteractedByUser, isFalse);
      accept = true;
      form.currentState!.reset();
      await tester.pump();
      expect(field.value, CheckState.unchecked);
      expect(requests, [CheckState.unchecked, CheckState.unchecked]);
    },
  );
  testWidgets(
    'required switch validates and a group resets to its initial enabled selections',
    (tester) async {
      final form = GlobalKey<FormState>(),
          toggle = SwitchController(required: true),
          group = CheckboxGroupController(const [
            CheckboxChoice('a', 'Alpha'),
            CheckboxChoice('b', 'Beta', disabled: true),
          ], required: true);
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          builder: (_, __) => Form(
            key: form,
            child: Column(
              children: [
                SdkSwitch(controller: toggle, child: const Text('Enable')),
                SdkCheckboxGroup(
                  label: 'Features',
                  controller: group,
                  parentLabel: 'All',
                ),
              ],
            ),
          ),
        ),
      );
      expect(form.currentState!.validate(), false);
      await tester.pump();
      await tester.tap(find.text('Enable'));
      await tester.tap(find.text('All'));
      await tester.pump();
      expect(toggle.value, true);
      expect(group.value, ['a']);
      expect(form.currentState!.validate(), true);
      form.currentState!.reset();
      await tester.pump();
      expect(group.value, isEmpty);
      expect(toggle.value, false);
    },
  );
}
