import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  for (final kind in ['dialog', 'popover']) {
    testWidgets(
      'an agent that opens a modal $kind finds what it covers out of reach in the next step',
      (tester) async {
        final registry = ObservationRegistry();
        final dialog = DialogController<void, void>();
        final popover = PopoverController<void, void>();
        final field = InputController();
        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xffffffff),
            onGenerateRoute: (_) => PageRouteBuilder<void>(
              pageBuilder: (_, _, _) => SdkObservationScope(
                registry: registry,
                child: Column(
                  children: [
                    SdkInput(label: 'Name', controller: field),
                    if (kind == 'dialog')
                      SdkDialog<void, void>(
                        title: 'Share',
                        trigger: 'Share',
                        controller: dialog,
                        content: (_) => const Text('Settings'),
                      )
                    else
                      SdkPopover<void, void>(
                        label: 'Share',
                        trigger: 'Share',
                        controller: popover,
                        modal: true,
                        content: (_) => const Text('Settings'),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        AgentResult? result;
        registry
            .act([
              AgentStep('Share', 'setOpen', [true]),
              AgentStep('Name', 'setValue', ['Ada']),
            ])
            .then((value) => result = value);
        for (var i = 0; i < 50 && result == null; i++) {
          await tester.pump(const Duration(milliseconds: 20));
        }
        expect(result?.status, AgentStatus.covered);
        expect(field.value, isEmpty);
        expect(dialog.isOpen || popover.isOpen, isTrue);
        await tester.pumpAndSettle();
      },
    );
  }
}
