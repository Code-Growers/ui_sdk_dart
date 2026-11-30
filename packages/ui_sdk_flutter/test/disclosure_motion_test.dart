import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('accordion exit can reverse without a stale completion', (
    tester,
  ) async {
    final settled = <bool>[];
    final c = AccordionController(['a'], initial: ['a']);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: SdkAccordion(
          controller: c,
          duration: const Duration(milliseconds: 200),
          onItemChangeComplete: (_, open) => settled.add(open),
          triggerBuilder: (_, __) => const Text('Title'),
          panelBuilder: (_) => const Text('Body'),
        ),
      ),
    );
    c.close('a');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    expect(find.text('Body'), findsOneWidget);
    c.open('a');
    await tester.pumpAndSettle();
    expect(settled, [true]);
    c.close('a');
    await tester.pumpAndSettle();
    expect(settled, [true, false]);
    expect(find.text('Body'), findsNothing);
  });
}
