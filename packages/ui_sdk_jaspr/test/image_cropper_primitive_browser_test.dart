@TestOn('browser')
library;

import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient('an authored image cropper loads its image and flips', (
    tester,
  ) async {
    late ImageCropperApi api;
    final src = Uri.dataFromString(
      '<svg xmlns="http://www.w3.org/2000/svg" width="80" height="60"></svg>',
      mimeType: 'image/svg+xml',
    ).toString();
    tester.pumpComponent(
      SdkPrimitive(
        definition: imageCropperPrimitive,
        options: SdkImageCropperOptions.declarative(id: 'photo', src: src),
        builder: (instance) {
          api = instance.api;
          return const SdkImageCropperPart();
        },
      ),
    );
    for (var i = 0; i < 60 && api.controller.crop == null; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 16));
    }
    await pumpEventQueue();
    expect((api.controller.width, api.controller.height), (80, 60));
    final root = web.document.getElementById('photo')!;
    expect(root.getAttribute('data-status'), 'loaded');
    expect(api.controller.agentActions()['flip']!(['horizontal']), isTrue);
    expect(api.controller.value.flipX, isTrue);
  });
}
