import 'dart:convert';

import 'package:flutter/services.dart';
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

  testWidgets(
    'Escape during a pan puts the crop back and leaves a dialog around it open',
    (tester) async {
      final c = ImageCropperController(width: 40, height: 20);
      final dialog = DialogController<void, void>();
      final other = FocusNode();
      addTearDown(other.dispose);
      final image = MemoryImage(
        base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAoAAAAFCAIAAADzBuo/AAAAEklEQVR4nGP4z8CAB+GTo7U0AEcnMc9o0FB3AAAAAElFTkSuQmCC',
        ),
      );
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => SdkDialog(
              title: 'Crop',
              controller: dialog,
              initialFocus: other,
              content: (_) => SizedBox(
                width: 200,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Focus(focusNode: other, child: const Text('Name')),
                    SdkImageCropper(
                      label: 'Preview',
                      controller: c,
                      image: image,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      dialog.open();
      await tester.pumpAndSettle();
      final before = c.value;
      final g = await tester.startGesture(
        tester.getCenter(find.bySemanticsLabel(CropHandle.move.label)),
      );
      await g.moveBy(const Offset(30, 0));
      await g.moveBy(const Offset(5, 0));
      await tester.pump();
      expect(c.dragging, isTrue);
      expect(other.hasPrimaryFocus, isTrue);
      expect(c.value, isNot(before));
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(c.value, before);
      expect(dialog.isOpen, isTrue);
      await g.up();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(dialog.isOpen, isFalse);
    },
  );
}
