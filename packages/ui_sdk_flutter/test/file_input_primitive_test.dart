import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('an authored file input picks and lists files', (tester) async {
    late FileInputApi api;
    final picked = SdkFile(
      handle: XFile.fromData(Uint8List(3), name: 'a.png'),
      name: 'a.png',
      size: 3,
      type: 'image/png',
    );
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => SdkPrimitive(
            definition: fileInputPrimitive,
            options: const SdkFileInputOptions<XFile>.declarative(
              id: 'upload',
              accept: 'image/*',
            ),
            builder: (instance) {
              api = instance.api;
              return SdkFileInputPart(onPick: () async => [picked]);
            },
          ),
        ),
      ),
    );
    await tester.tap(find.text('Choose files'));
    await tester.pumpAndSettle();
    expect(api.controller.value.map((f) => f.name), ['a.png']);
    expect(find.textContaining('a.png'), findsWidgets);
  });
}
