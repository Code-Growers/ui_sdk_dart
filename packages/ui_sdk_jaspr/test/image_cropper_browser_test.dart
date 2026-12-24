@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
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
    final zoom = root.querySelector(
      '[data-slot=image-cropper-zoom]',
    ) as web.HTMLInputElement;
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

  testClient(
    'Escape during a pan puts the crop back and leaves a dialog around it open',
    (tester) async {
      final c = ImageCropperController(width: 80, height: 60);
      final dialog = DialogController<void, void>();
      tester.pumpComponent(
        SdkDialog(
          id: 'dialog',
          title: 'Crop',
          trigger: 'Open',
          controller: dialog,
          content: (_) => div(
            attributes: {'style': 'width:200px'},
            [
              SdkImageCropper(
                id: 'photo',
                label: 'Photo',
                src: 'data:,',
                controller: c,
              ),
            ],
          ),
        ),
      );
      dialog.open();
      await pumpEventQueue();
      final selection = web.document.getElementById('photo-selection')!;
      final before = c.value;
      void pointer(String type, int x) => selection.dispatchEvent(
        web.PointerEvent(
          type,
          web.PointerEventInit(
            bubbles: true,
            cancelable: true,
            pointerId: 1,
            isPrimary: true,
            clientX: x,
            clientY: 50,
          ),
        ),
      );
      web.KeyboardEvent escape() {
        final event = web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: 'Escape', bubbles: true, cancelable: true),
        );
        selection.dispatchEvent(event);
        return event;
      }

      pointer('pointerdown', 50);
      pointer('pointermove', 60);
      expect(c.value, isNot(before));
      expect(escape().defaultPrevented, isTrue);
      expect(c.value, before);
      expect(dialog.isOpen, isTrue);
      escape();
      expect(dialog.isOpen, isFalse);
    },
  );

  for (final frame in [false, true]) {
    testClient(
      'a touch scrolls the page where there is nothing to drag (frame=$frame)',
      (tester) async {
        List<bool> takes(String id) => [
          for (final slot in ['viewport', 'selection', 'handle'])
            if (web.document.querySelector(
                  '#$id [data-slot=image-cropper-$slot]',
                )
                case final el?)
              el.getAttribute('style')!.contains('touch-action:none'),
        ];
        SdkImageCropper cropper(String id, ImageCropperController c) =>
            SdkImageCropper(id: id, label: id, src: 'data:,', controller: c);
        tester.pumpComponent(
          div([
            cropper(
              'ready',
              ImageCropperController(width: 80, height: 60, frame: frame),
            ),
            cropper(
              'disabled',
              ImageCropperController(
                width: 80,
                height: 60,
                frame: frame,
                disabled: true,
              ),
            ),
            cropper('loading', ImageCropperController(frame: frame)),
          ]),
        );
        expect(takes('ready'), frame ? [true, false] : [false, true, true]);
        expect(takes('disabled'), everyElement(isFalse));
        expect(takes('loading'), [false]);
      },
    );
  }
}
