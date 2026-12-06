import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets(
    'the image provider supplies natural dimensions without a premeasured controller',
    (tester) async {
      final c = ImageCropperController();
      final image = MemoryImage(
        base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAoAAAAFCAIAAADzBuo/AAAAEklEQVR4nGP4z8CAB+GTo7U0AEcnMc9o0FB3AAAAAElFTkSuQmCC',
        ),
      );
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          builder: (_, __) => Center(
            child: SizedBox(
              width: 100,
              child: SdkImageCropper(
                label: 'Preview',
                controller: c,
                image: image,
              ),
            ),
          ),
        ),
      );
      for (var i = 0; i < 50 && c.status == CropLoadStatus.loading; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      expect(c.status, CropLoadStatus.loaded);
      expect((c.crop?.width, c.crop?.height), (8, 4));
    },
  );

  testWidgets('native controls update the crop viewport orientation and zoom', (
    tester,
  ) async {
    final commits = <CropReason>[];
    final c = ImageCropperController(
      width: 40,
      height: 20,
      onCommit: (_, reason) => commits.add(reason),
    );
    final image = MemoryImage(
      base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAoAAAAFCAIAAADzBuo/AAAAEklEQVR4nGP4z8CAB+GTo7U0AEcnMc9o0FB3AAAAAElFTkSuQmCC',
      ),
    );
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        builder: (_, __) => Center(
          child: SizedBox(
            width: 150,
            child: SdkImageCropper(
              label: 'Preview',
              controller: c,
              image: image,
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Rotate'));
    await tester.pump();
    expect(c.value.rotation, 90);
    await tester.tap(find.text('Zoom in'));
    await tester.pump();
    expect(c.zoom, greaterThan(1.25));
    await tester.tap(find.text('Flip vertically'));
    await tester.pump();
    expect(c.value.flipY, isTrue);
    commits.clear();
    final range = tester.getRect(find.byType(SdkSlider));
    final pointer = await tester.startGesture(range.center);
    await pointer.moveBy(Offset(range.width / 4, 0));
    await tester.pump();
    expect(commits, isEmpty);
    await pointer.up();
    expect(commits, [CropReason.zoom]);
  });
}
