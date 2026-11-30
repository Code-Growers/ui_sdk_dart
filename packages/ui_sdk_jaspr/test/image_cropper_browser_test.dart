@TestOn('browser')
library;

import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient('native image load establishes dimensions and reveals the crop', (
    tester,
  ) async {
    final commits = <CropReason>[];
    final c = ImageCropperController(
      circle: true,
      onCommit: (_, reason) => commits.add(reason),
    );
    final src = Uri.dataFromString(
      '<svg xmlns="http://www.w3.org/2000/svg" width="80" height="60"></svg>',
      mimeType: 'image/svg+xml',
    ).toString();
    tester.pumpComponent(
      SdkImageCropper(id: 'photo', label: 'Photo', src: src, controller: c),
    );
    for (var i = 0; i < 60 && c.crop == null; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 16));
    }
    await pumpEventQueue();
    expect((c.width, c.height), (80, 60));
    expect((c.crop?.width, c.crop?.height), (64, 48));
    final root = web.document.getElementById('photo')!;
    expect(root.getAttribute('data-status'), 'loaded');
    expect(root.getAttribute('data-shape'), 'circle');
    final zoom =
        root.querySelector('[data-slot=image-cropper-zoom]')
            as web.HTMLInputElement;
    c.focus();
    final selection = root.querySelector(
      '[data-slot=image-cropper-selection]',
    )!;
    expect(web.document.activeElement, selection);
    expect(selection.querySelector('[data-slot=image-cropper-handle]'), isNull);
    expect(
      root
          .querySelector('[aria-label="Top edge"]')!
          .getAttribute('aria-orientation'),
      'vertical',
    );
    selection.dispatchEvent(
      web.KeyboardEvent(
        'keydown',
        web.KeyboardEventInit(key: 'R', shiftKey: true),
      ),
    );
    expect(c.value.rotation, 270);
    commits.clear();
    zoom.value = '2';
    zoom.dispatchEvent(web.Event('input'));
    zoom.value = '3';
    zoom.dispatchEvent(web.Event('input'));
    expect(commits, isEmpty);
    zoom.dispatchEvent(web.Event('change'));
    expect(commits, [CropReason.zoom]);
    (root.querySelector('[data-direction=vertical]') as web.HTMLButtonElement)
        .click();
    expect(c.value.flipY, isTrue);
    expect(c.value.flipX, isFalse);
    c.begin();
    await pumpEventQueue();
    expect(
      root
          .querySelector('[data-slot=image-cropper-grid]')!
          .hasAttribute('data-dragging'),
      isTrue,
    );
    c.finish();
    await pumpEventQueue();
    expect(
      root
          .querySelector('[data-slot=image-cropper-grid]')!
          .hasAttribute('data-dragging'),
      isFalse,
    );
    expect(root.querySelectorAll('[data-slot=image-cropper-handle]').length, 8);
  });
}
