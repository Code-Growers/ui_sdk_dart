import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  for (final popup in [false, true]) {
    for (final virtual in [false, true]) {
      testWidgets(
        'typeahead uses mounted option text (select=$popup, virtual=$virtual)',
        (tester) async {
          const options = [
            SelectOption('1', 'One'),
            SelectOption('2', 'Two'),
            SelectOption('3', 'Three'),
          ];
          final list = ListboxController(options);
          final select = SelectController(options);
          Widget row(SelectOption option, bool _, bool _) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const ExcludeSemantics(child: Text('Badge')),
              const Offstage(child: Text('Internal')),
              Text(switch (option.value) {
                '1' => 'First',
                '2' => 'New Moon',
                _ => 'New York',
              }),
            ],
          );
          await tester.pumpWidget(
            WidgetsApp(
              color: const Color(0xff333333),
              onGenerateRoute: (_) => PageRouteBuilder<void>(
                pageBuilder: (_, _, _) => Center(
                  child: popup
                      ? SdkSelect(
                          label: 'Choices',
                          controller: select,
                          virtualFocus: virtual,
                          triggerBuilder: (_, _, _) => const Text('Choose'),
                          optionBuilder: row,
                        )
                      : SdkListbox(
                          label: 'Choices',
                          controller: list,
                          virtualFocus: virtual,
                          itemBuilder: row,
                        ),
                ),
              ),
            ),
          );
          await tester.tap(find.text(popup ? 'Choose' : 'First'));
          await tester.pumpAndSettle();
          String? active() => popup ? select.active : list.active;
          Future<void> key(LogicalKeyboardKey key, String ch) async {
            await tester.sendKeyEvent(key, character: ch);
            await tester.pump();
          }

          await key(LogicalKeyboardKey.keyN, 'n');
          expect(active(), '2');
          await key(LogicalKeyboardKey.keyE, 'e');
          await key(LogicalKeyboardKey.keyW, 'w');
          await key(LogicalKeyboardKey.space, ' ');
          await key(LogicalKeyboardKey.keyY, 'y');
          expect(active(), '3');
          if (popup) expect(select.isOpen, true);
        },
      );
    }
  }
}
