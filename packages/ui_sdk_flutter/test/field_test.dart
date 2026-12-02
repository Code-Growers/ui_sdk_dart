import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('radio and checkbox groups use the nearest field set legend', (
    tester,
  ) async {
    final registry = ObservationRegistry();
    final radio = RadioController(['x']);
    final checks = CheckboxGroupController(const [
      CheckboxChoice('x', 'Alpha'),
    ]);
    Future<void> mount(String name) => tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: SdkObservationScope(
          registry: registry,
          child: SdkFieldSet(
            legend: 'Outer',
            children: [
              SdkFieldSet(
                legend: name,
                legends: const [FieldText('today', 'today')],
                children: [
                  SdkRadioGroup<String>(
                    controller: radio,
                    itemBuilder: (_, _, _) => const Text('Alpha'),
                  ),
                  SdkCheckboxGroup(controller: checks),
                  SdkRadioGroup<String>(
                    label: 'Own name',
                    controller: RadioController(['y']),
                    itemBuilder: (_, _, _) => const Text('Beta'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    await mount('Options');
    final refs = registry
        .query(within: 'Options today')
        .map((e) => e.ref)
        .toList();
    expect(refs, hasLength(2));
    expect(registry.query(within: 'Own name').single.component, 'radio');
    await mount('Sizes');
    expect(registry.query(within: 'Options today'), isEmpty);
    expect(registry.query(within: 'Sizes today').map((e) => e.ref), refs);
    final semantics = tester.widgetList<Semantics>(find.byType(Semantics));
    expect(
      semantics.where((s) => s.properties.label == 'Sizes today'),
      hasLength(3),
    );
  });

  testWidgets(
    'form validation reveals an error, editing clears it, reset restores text',
    (tester) async {
      final form = GlobalKey<FormState>(), c = InputController();
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff333333),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, __, ___) => Center(
              child: Form(
                key: form,
                child: SdkField(
                  label: 'Title',
                  controller: c,
                  required: true,
                  errors: const [
                    FieldErrorMessage(
                      'missing',
                      'Enter a title',
                      match: FieldValidity.valueMissing,
                    ),
                    FieldErrorMessage(
                      'permanent',
                      'A public title',
                      visible: true,
                    ),
                  ],
                  builder: (field) => field.input(),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Enter a title'), findsNothing);
      expect(find.text('A public title'), findsOneWidget);
      expect(form.currentState!.validate(), false);
      await tester.pump();
      expect(find.text('Enter a title'), findsOneWidget);
      await tester.enterText(find.byType(EditableText), 'Release');
      await tester.pump();
      expect(c.value, 'Release');
      expect(find.text('Enter a title'), findsNothing);
      form.currentState!.reset();
      await tester.pump();
      expect(c.value, '');
    },
  );
}
