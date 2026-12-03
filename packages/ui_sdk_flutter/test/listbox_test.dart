import 'dart:ui' show SemanticsRole;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('grouped options have a named list as their semantic parent', (
    tester,
  ) async {
    final c = ListboxController(const [
      SelectOption('a', 'Almond', group: 'Nuts'),
      SelectOption('k', 'Kiwi'),
    ]);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xff333333),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => Center(
            child: SdkListbox(label: 'Choices', controller: c),
          ),
        ),
      ),
    );
    final almond = find.semantics.byLabel('Almond').evaluate().single;
    expect(almond.getSemanticsData().role, SemanticsRole.listItem);
    expect(almond.parent!.label, 'Nuts');
    expect(almond.parent!.getSemanticsData().role, SemanticsRole.list);
    expect(
      find.semantics.byLabel('Kiwi').evaluate().single.parent!.label,
      'Choices',
    );
  });

  for (final horizontal in [false, true]) {
    for (final keep in [false, true]) {
      testWidgets(
        'initial and keyboard reveal use the bounded list viewport (horizontal=$horizontal, keep=$keep)',
        (tester) async {
          final c = ListboxController(
            [for (var i = 0; i < 50; i++) SelectOption('$i', 'Item $i')],
            initial: ['35'],
          );
          final page = ScrollController();
          addTearDown(page.dispose);
          await tester.pumpWidget(
            WidgetsApp(
              color: const Color(0xff333333),
              onGenerateRoute: (_) => PageRouteBuilder<void>(
                pageBuilder: (_, _, _) => SingleChildScrollView(
                  controller: page,
                  child: Column(
                    children: [
                      const SizedBox(height: 250),
                      SizedBox(
                        width: 180,
                        height: 96,
                        child: Directionality(
                          textDirection: horizontal
                              ? TextDirection.rtl
                              : TextDirection.ltr,
                          child: SdkListbox(
                            label: 'Choices',
                            controller: c,
                            horizontal: horizontal,
                            keepInView: keep,
                            virtualFocus: true,
                            itemBuilder: (o, _, _) => SizedBox(
                              width: 80,
                              height: 30,
                              child: Text(o.label),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 800),
                    ],
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final list = find.byType(SdkListbox);
          final inner = find.descendant(
            of: list,
            matching: find.byType(SingleChildScrollView),
          );
          final position = tester
              .state<ScrollableState>(
                find.descendant(of: inner, matching: find.byType(Scrollable)),
              )
              .position;
          void check(String label) {
            final row = tester.getRect(find.text(label)),
                viewport = tester.getRect(inner);
            expect(
              horizontal
                  ? row.left >= viewport.left - 1 &&
                        row.right <= viewport.right + 1
                  : row.top >= viewport.top - 1 &&
                        row.bottom <= viewport.bottom + 1,
              keep,
            );
            expect(page.offset, 0);
          }

          check('Item 35');
          final node = tester
              .widgetList<Focus>(
                find.descendant(of: list, matching: find.byType(Focus)),
              )
              .firstWhere((f) => f.onKeyEvent != null)
              .focusNode!;
          expect(node.hasFocus, false);
          node.requestFocus();
          await tester.pump();
          await tester.sendKeyEvent(LogicalKeyboardKey.end);
          await tester.pumpAndSettle();
          expect(c.active, '49');
          check('Item 49');
          await tester.sendKeyEvent(LogicalKeyboardKey.home);
          await tester.pumpAndSettle();
          expect(position.pixels, 0);
          expect(page.offset, 0);
        },
      );
    }
  }

  testWidgets('keyboard preview and activation preserve multi selection', (
    tester,
  ) async {
    final c = ListboxController(const [
      SelectOption('a', 'Alpha'),
      SelectOption('b', 'Beta', disabled: true),
      SelectOption('c', 'Charlie'),
    ], multiple: true);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xff222222),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, __, ___) => Center(
            child: SdkListbox(label: 'Letters', controller: c),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Alpha'));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(c.active, 'c');
    expect(c.value, ['a']);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(c.value, ['a', 'c']);
  });
}
