import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

class _TestImage extends ImageProvider<_TestImage> {
  final result = Completer<ImageInfo>();
  @override
  Future<_TestImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);
  @override
  ImageStreamCompleter loadImage(_TestImage key, ImageDecoderCallback decode) =>
      OneFrameImageStreamCompleter(result.future);
}

void main() {
  testWidgets(
    'loaded frame replaces the fallback and a new source keeps that frame until settled',
    (tester) async {
      final first = _TestImage(), second = _TestImage();
      final events = <AvatarStatus>[];
      Widget view(ImageProvider image) => Directionality(
        textDirection: TextDirection.ltr,
        child: SdkAvatar(
          label: 'Ada',
          fallback: const Text('AL'),
          image: image,
          onStatus: (s, _) => events.add(s),
        ),
      );
      await tester.pumpWidget(view(first));
      expect(find.text('AL'), findsOneWidget);
      first.result.complete(
        ImageInfo(image: (await tester.runAsync(() => createTestImage()))!),
      );
      await tester.pump();
      await tester.pump();
      expect(events.last, AvatarStatus.loaded);
      expect(find.text('AL'), findsNothing);
      await tester.pumpWidget(view(second));
      expect(find.text('AL'), findsNothing);
      second.result.completeError(StateError('decode'));
      await tester.pump();
      await tester.pumpAndSettle();
      expect(find.text('AL'), findsOneWidget);
      expect(events.last, AvatarStatus.error);
    },
  );

  testWidgets('delayed fallback, failed image and removal', (tester) async {
    final events = <AvatarStatus>[];
    Widget view(ImageProvider? image) => Directionality(
      textDirection: TextDirection.ltr,
      child: SdkAvatar(
        label: 'Ada',
        image: image,
        delay: const Duration(milliseconds: 20),
        fallback: const Text('AL'),
        onStatus: (s, _) => events.add(s),
      ),
    );
    await tester.pumpWidget(view(null));
    expect(find.text('AL'), findsNothing);
    await tester.pump(const Duration(milliseconds: 25));
    expect(find.text('AL'), findsOneWidget);
    final image = _TestImage();
    await tester.pumpWidget(view(image));
    image.result.completeError(StateError('test decode failure'));
    await tester.pump();
    await tester.pump();
    expect(events, contains(AvatarStatus.error));
    await tester.pumpWidget(view(null));
    expect(events.last, AvatarStatus.idle);
  });
}
