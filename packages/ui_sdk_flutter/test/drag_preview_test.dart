import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets(
    'a drag snapshot escapes clipping, preserves the grab offset and lets hits through',
    (tester) async {
      final boundary = GlobalKey(), focus = FocusNode();
      addTearDown(focus.dispose);
      final taps = <String>[];
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xff333333),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => Stack(
              children: [
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => taps.add('page'),
                  ),
                ),
                Positioned(
                  left: 30,
                  top: 50,
                  width: 120,
                  height: 50,
                  child: ClipRect(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: RepaintBoundary(
                        key: boundary,
                        child: Focus(
                          focusNode: focus,
                          child: GestureDetector(
                            onTap: () => taps.add('source'),
                            child: const Text('Drag me'),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      focus.requestFocus();
      await tester.pump();
      final rect = tester.getRect(find.byKey(boundary));
      final from = (x: rect.left + 12, y: rect.top + 6);
      final preview = bindDragPreview(boundary.currentContext!, from);
      await tester.pump();
      final copy = find.byType(RawImage);
      expect(tester.getRect(copy), rect);
      expect(focus.hasPrimaryFocus, true);
      expect(find.text('Drag me'), findsOneWidget);
      preview.move(from.x + 200, from.y + 100);
      await tester.pump();
      expect(tester.getRect(copy), rect.shift(const Offset(200, 100)));
      await tester.tapAt(tester.getCenter(copy));
      expect(taps, ['page']);
      preview.remove();
      preview.remove();
      preview.move(0, 0);
      await tester.pumpAndSettle();
      expect(copy, findsNothing);
      expect(tester.getRect(find.byKey(boundary)), rect);
    },
  );
}
