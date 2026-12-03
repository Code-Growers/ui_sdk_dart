import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  for (final family in ['dialog', 'nonmodal dialog', 'popover', 'menu']) {
    for (final remove in [false, true]) {
      testWidgets(
        'a $family whose detached trigger is ${remove ? 'removed' : 'disabled'} returns to the following control',
        (tester) async {
          final dialog = DialogController<void, void>();
          final popover = PopoverController<void, void>();
          final menu = SdkMenuController(const [MenuEntry('one', 'Option')]);
          final after = FocusNode(), inside = FocusNode();
          addTearDown(after.dispose);
          addTearDown(inside.dispose);
          var available = true;
          late StateSetter rebuild;
          await tester.pumpWidget(
            WidgetsApp(
              color: const Color(0xffffffff),
              onGenerateRoute: (_) => PageRouteBuilder<void>(
                pageBuilder: (_, _, _) => StatefulBuilder(
                  builder: (_, setState) {
                    rebuild = setState;
                    Widget content(void _) =>
                        Focus(focusNode: inside, child: const Text('Editor'));
                    return Column(
                      children: [
                        Focus(
                          canRequestFocus: false,
                          child: Row(
                            children: [
                              const Focus(child: Text('Previous')),
                              if (available || !remove)
                                switch (family) {
                                  'popover' => SdkPopoverTrigger<void, void>(
                                    controller: popover,
                                    child: const Text('Inspect'),
                                    disabled: !available,
                                  ),
                                  'menu' => SdkMenuTrigger(
                                    controller: menu,
                                    child: const Text('Inspect'),
                                    disabled: !available,
                                  ),
                                  _ => SdkDialogTrigger<void, void>(
                                    controller: dialog,
                                    label: 'Inspect',
                                    disabled: !available,
                                  ),
                                },
                              Focus(
                                focusNode: after,
                                child: const Text('Next'),
                              ),
                            ],
                          ),
                        ),
                        switch (family) {
                          'popover' => SdkPopover<void, void>(
                            controller: popover,
                            label: 'Preview',
                            trigger: 'Primary',
                            initialFocusNode: inside,
                            content: content,
                          ),
                          'menu' => SdkMenu(controller: menu, label: 'Primary'),
                          _ => SdkDialog<void, void>(
                            controller: dialog,
                            title: 'Preview',
                            trigger: 'Primary',
                            initialFocus: inside,
                            modal: family == 'dialog',
                            content: content,
                          ),
                        },
                      ],
                    );
                  },
                ),
              ),
            ),
          );
          await tester.tap(find.text('Inspect'));
          await tester.pumpAndSettle();
          if (family == 'menu') {
            expect(menu.open, isTrue);
          } else {
            expect(inside.hasPrimaryFocus, isTrue);
          }
          rebuild(() => available = false);
          await tester.pumpAndSettle();
          if (family == 'menu') {
            menu.setOpen(false, reason: MenuReason.escape);
          } else if (family == 'popover') {
            popover.close();
          } else {
            dialog.close();
          }
          await tester.pumpAndSettle();
          expect(after.hasPrimaryFocus, isTrue);
        },
      );
    }
  }
}
