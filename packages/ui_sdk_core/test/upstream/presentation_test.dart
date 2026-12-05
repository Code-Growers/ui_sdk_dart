import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream presentation.test.ts cases that the core
/// decides. Dart keeps presentation on the options and the renderer reads
/// [PopupPresentation.resolvesToSheet] when it opens.
void main() {
  group('presentation', () {
    test('is the default unless set, and the content says which', () {
      const options = SdkPopoverOptions.declarative(id: 'p', defaultOpen: true);
      expect(options.presentation, PopupPresentation.popover);
      expect(options.presentation.resolvesToSheet, isFalse);
    });

    test('"sheet" presents as a sheet from the start, in a viewport', () {
      const options = SdkPopoverOptions.declarative(
        id: 'p',
        defaultOpen: true,
        presentation: PopupPresentation.sheet,
      );
      expect(options.presentation.resolvesToSheet, isTrue);
      expect(
        presentsAsSheet(
          PopupPresentation.sheet,
          width: 1440,
          coarsePointer: false,
        ),
        isTrue,
      );
    });

    test('"auto" stays the default without a small touch screen', () {
      const options = SdkDialogOptions.declarative(
        id: 'd',
        presentation: PopupPresentation.auto,
      );
      // No media queries on the VM.
      expect(options.presentation.resolvesToSheet, isFalse);
      for (final (width, coarse) in [
        (1440.0, false),
        (400.0, false),
        (1024.0, true),
      ]) {
        expect(
          presentsAsSheet(
            PopupPresentation.auto,
            width: width,
            coarsePointer: coarse,
          ),
          isFalse,
          reason: '$width $coarse',
        );
      }
      expect(
        presentsAsSheet(
          PopupPresentation.auto,
          width: 400,
          coarsePointer: true,
        ),
        isTrue,
      );
    });
  });
}
