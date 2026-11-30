import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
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
