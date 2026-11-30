import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets(
    'an input validates, saves, resets and inherits fieldset disabling',
    (tester) async {
      final c = InputController();
      final f = GlobalKey<FormState>();
      String? saved;
      Widget view(bool disabled) => Directionality(
        textDirection: TextDirection.ltr,
        child: Form(
          key: f,
          child: SdkFieldSet(
            legend: 'Details',
            disabled: disabled,
            children: [
              SdkInput(
                label: 'Title',
                controller: c,
                required: true,
                onSaved: (value) => saved = value,
              ),
            ],
          ),
        ),
      );
      await tester.pumpWidget(view(false));
      expect(f.currentState!.validate(), false);
      await tester.pump();
      expect(find.text('This field is required.'), findsOneWidget);
      c.setValue('Report');
      expect(f.currentState!.validate(), true);
      f.currentState!.save();
      expect(saved, 'Report');
      f.currentState!.reset();
      expect(c.value, isEmpty);
      await tester.pumpWidget(view(true));
      expect(
        tester.widget<EditableText>(find.byType(EditableText)).readOnly,
        true,
      );
      expect(f.currentState!.validate(), true);
    },
  );

  testWidgets(
    'Escape clears and preserves focus, disabled field set prevents editing',
    (tester) async {
      final c = InputController(initial: 'query');
      Widget view(bool disabled) => Directionality(
        textDirection: TextDirection.ltr,
        child: SdkFieldSet(
          legend: 'Search',
          disabled: disabled,
          children: [SdkInputGroup(label: 'Query', controller: c)],
        ),
      );
      await tester.pumpWidget(view(false));
      await tester.tap(find.byType(EditableText));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(c.value, isEmpty);
      expect(
        tester
            .widget<EditableText>(find.byType(EditableText))
            .focusNode
            .hasFocus,
        true,
      );
      c.setValue('again');
      await tester.pumpWidget(view(true));
      expect(find.text('Clear'), findsNothing);
      expect(
        tester.widget<EditableText>(find.byType(EditableText)).readOnly,
        true,
      );
    },
  );
}
