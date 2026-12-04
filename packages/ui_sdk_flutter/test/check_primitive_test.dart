import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

/// An authored checkbox or switch root wired through its typed slot.
class _Root<T> extends StatelessWidget {
  const _Root(this.view, this.label, {this.child});
  final CheckRootState<T> view;
  final String label;
  final Widget? child;
  @override
  Widget build(BuildContext context) => SdkPrimitivePart(
    slot: 'root',
    builder: (_) => Focus(
      canRequestFocus: !view.disabled,
      child: GestureDetector(
        onTap: view.press,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [Text('$label ${view.mixed ? 'mixed' : view.on}'), ?child],
        ),
      ),
    ),
  );
}

void main() {
  testWidgets(
    'authored checkbox and switch parts press, focus and follow their field set',
    (tester) async {
      final terms = CheckboxController(initial: CheckState.mixed);
      final disabled = ValueNotifier(false);
      final alerts = <bool>[];
      late CheckApi<CheckState> api;
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => ValueListenableBuilder<bool>(
              valueListenable: disabled,
              builder: (_, locked, _) => Column(
                children: [
                  SdkFieldSet(
                    legend: 'Consent',
                    disabled: locked,
                    children: [
                      SdkPrimitive(
                        definition: checkboxPrimitive,
                        options: SdkCheckboxOptions(controller: terms),
                        builder: (instance) => _Root(
                          (
                            api = instance.api,
                            instance.parts.root.resolve(null),
                          ).$2,
                          'terms',
                          child: SdkPrimitivePart(
                            slot: 'indicator',
                            builder: (_) => Text(
                              instance.parts.indicator.resolve(false).present
                                  ? 'mark'
                                  : '',
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  SdkPrimitive(
                    definition: switchPrimitive,
                    options: SdkSwitchOptions.declarative(
                      onCheckedChange: (change) => alerts.add(change.value),
                    ),
                    builder: (instance) => _Root(
                      instance.parts.root.resolve(null),
                      'alerts',
                      child: Text(
                        instance.parts.thumb.resolve(null).on ? 'on' : 'off',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      expect(find.text('terms mixed'), findsOneWidget);
      expect(find.text('mark'), findsOneWidget);
      await tester.tap(find.text('terms mixed'));
      await tester.pump();
      expect(terms.value, CheckState.checked);
      await tester.tap(find.text('terms true'));
      await tester.pump();
      expect(find.text('mark'), findsNothing);

      await tester.tap(find.text('alerts false'));
      await tester.pump();
      expect(alerts, [true]);
      expect(find.text('on'), findsOneWidget);

      terms.focus();
      await tester.pump();
      final node = Focus.of(tester.element(find.text('terms false')));
      expect(node.hasPrimaryFocus, isTrue);

      disabled.value = true;
      await tester.pump();
      // The field set blocks pointers, and the checkbox inherits its state.
      expect(api.disabled, isTrue);
      expect(api.press(), isFalse);
      expect(terms.value, CheckState.unchecked);
      disabled.value = false;
      await tester.pump();
      expect(api.press(), isTrue);
    },
  );
}
