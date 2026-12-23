import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/src/list_option_reveal.dart';

void main() {
  testWidgets('a hovered row stays put, and a highlighted one scrolls in', (
    tester,
  ) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    late void Function(int) highlight;
    var active = 0;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 100,
            height: 90,
            child: StatefulBuilder(
              builder: (_, setState) {
                highlight = (i) => setState(() => active = i);
                return SingleChildScrollView(
                  controller: scroll,
                  child: Column(
                    children: [
                      for (var i = 0; i < 6; i++)
                        ListOptionReveal(
                          active: active == i,
                          child: MouseRegion(
                            onHover: (_) => highlight(i),
                            child: SizedBox(height: 40, width: 100),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(50, 10));
    addTearDown(mouse.removePointer);
    await tester.pump();
    // The third row shows only its first ten pixels.
    await mouse.moveTo(const Offset(50, 85));
    await tester.pump();
    await tester.pump();
    expect(active, 2);
    expect(scroll.offset, 0);
    highlight(3);
    await tester.pump();
    await tester.pump();
    expect(scroll.offset, 70);
    highlight(0);
    await tester.pump();
    await tester.pump();
    expect(scroll.offset, 0);
  });
}
