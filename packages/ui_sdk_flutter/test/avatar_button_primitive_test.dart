import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

Widget _app(Widget child) => WidgetsApp(
  color: const Color(0xffffffff),
  onGenerateRoute: (_) => PageRouteBuilder<void>(
    pageBuilder: (_, _, _) => Align(alignment: Alignment.topLeft, child: child),
  ),
);

void main() {
  testWidgets('an authored avatar shows its fallback after a failed image', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        SdkPrimitive(
          definition: avatarPrimitive,
          options: const SdkAvatarOptions(),
          builder: (instance) {
            final parts = instance.parts;
            final image = parts.image.resolve(null);
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SdkPrimitivePart(
                  slot: 'image',
                  builder: (_) => GestureDetector(
                    onTap: () {
                      image.source(hasImage: true);
                      parts.image.resolve(null).settle(loaded: false);
                    },
                    child: Text('image ${image.status.name}'),
                  ),
                ),
                if (parts.fallback.resolve(null).visible) const Text('AL'),
              ],
            );
          },
        ),
      ),
    );
    expect(find.text('image idle'), findsOneWidget);
    expect(find.text('AL'), findsOneWidget);
    await tester.tap(find.text('image idle'));
    await tester.pump();
    expect(find.text('image error'), findsOneWidget);
    expect(find.text('AL'), findsOneWidget);
  });

  testWidgets('an authored button holds its action and follows its field set', (
    tester,
  ) async {
    final work = Completer<void>();
    final locked = ValueNotifier(false);
    var presses = 0;
    await tester.pumpWidget(
      _app(
        ValueListenableBuilder<bool>(
          valueListenable: locked,
          builder: (_, disabled, _) => SdkFieldSet(
            legend: 'Actions',
            disabled: disabled,
            children: [
              SdkPrimitive(
                definition: buttonPrimitive,
                options: SdkButtonOptions(
                  action: () {
                    presses++;
                    return work.future;
                  },
                ),
                builder: (instance) {
                  final root = instance.parts.root.resolve(null);
                  return GestureDetector(
                    onTap: root.press,
                    child: Text(
                      root.disabled
                          ? 'disabled'
                          : root.pending
                          ? 'pending'
                          : 'Save',
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.text('Save'));
    await tester.pump();
    expect(find.text('pending'), findsOneWidget);
    await tester.tap(find.text('pending'));
    expect(presses, 1);
    work.complete();
    await tester.pump();
    await tester.pump();
    expect(find.text('Save'), findsOneWidget);
    locked.value = true;
    await tester.pump();
    await tester.pump();
    expect(find.text('disabled'), findsOneWidget);
  });
}
