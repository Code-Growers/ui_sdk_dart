import 'dart:typed_data';
import 'package:cross_file/cross_file.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets('form validates, saves and resets selected files', (
    tester,
  ) async {
    final form = GlobalKey<FormState>();
    final owner = NativeFileInputController(required: true);
    final attachment = SdkFile(
      name: 'a.txt',
      size: 0,
      handle: XFile.fromData(Uint8List(0), name: 'a.txt'),
    );
    List<SdkFile<XFile>>? saved;
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        builder: (_, __) => Form(
          key: form,
          child: SdkFileInput(
            controller: owner,
            label: 'Attachment',
            onSaved: (files) => saved = files,
          ),
        ),
      ),
    );
    expect(form.currentState!.validate(), false);
    await tester.pump();
    expect(find.text('Choose a file.'), findsOneWidget);
    owner.receive([attachment]);
    expect(form.currentState!.validate(), true);
    form.currentState!.save();
    expect(saved, [attachment]);
    form.currentState!.reset();
    expect(owner.value, isEmpty);
  });

  testWidgets('chooser results use shared validation and attachment removal', (
    tester,
  ) async {
    final c = NativeFileInputController(accept: '.txt', multiple: true);
    var opens = 0;
    SdkFile<XFile> sample(String name) => SdkFile(
      name: name,
      handle: XFile.fromData(Uint8List(3), name: name),
      size: 3,
    );
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, __, ___) => Center(
            child: SdkFileInput(
              controller: c,
              label: 'Files',
              onPick: () async {
                opens++;
                return [sample('trace.txt'), sample('photo.png')];
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose files'));
    await tester.pumpAndSettle();
    expect(opens, 1);
    expect(c.value.single.name, 'trace.txt');
    expect(find.text('1 file accepted. 1 file rejected.'), findsOneWidget);
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(c.value, isEmpty);
    expect(find.text('trace.txt removed.'), findsOneWidget);
  });
}
