import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('an authored image cropper rotates from its controls', (
    tester,
  ) async {
    late ImageCropperApi api;
    final image = MemoryImage(
      base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAoAAAAFCAIAAADzBuo/AAAAEklEQVR4nGP4z8CAB+GTo7U0AEcnMc9o0FB3AAAAAElFTkSuQmCC',
      ),
    );
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        builder: (_, _) => Center(
          child: SizedBox(
            width: 150,
            child: SdkPrimitive(
              definition: imageCropperPrimitive,
              options: const SdkImageCropperOptions.declarative(
                id: 'crop',
                width: 40,
                height: 20,
              ),
              builder: (instance) {
                api = instance.api;
                return SdkImageCropperPart(image: image);
              },
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Rotate'));
    await tester.pump();
    expect(api.controller.value.rotation, 90);
  });
}
