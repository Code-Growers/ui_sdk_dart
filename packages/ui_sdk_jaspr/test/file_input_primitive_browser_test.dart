@TestOn('browser')
library;

import 'dart:js_interop';

import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient('an authored file input lists and removes files', (tester) async {
    late FileInputApi api;
    tester.pumpComponent(
      SdkPrimitive(
        definition: fileInputPrimitive,
        options: const SdkFileInputOptions<web.File>.declarative(
          id: 'upload',
          multiple: true,
        ),
        builder: (instance) {
          api = instance.api;
          return const SdkFileInputPart();
        },
      ),
    );
    await pumpEventQueue();
    final native = web.document.getElementById('upload');
    expect(native, isNotNull);
    final file = web.File(<JSAny>['hi'.toJS].toJS, 'a.txt');
    final controller = api.controller as FileInputController<web.File>;
    expect(
      controller.receive([
        SdkFile<web.File>(handle: file, name: 'a.txt', size: 2),
      ]),
      isTrue,
    );
    await pumpEventQueue();
    expect(web.document.body!.textContent, contains('a.txt'));
    expect(api.controller.agentActions()['clear']!([]), isTrue);
    await pumpEventQueue();
    expect(api.controller.value, isEmpty);
  });
}
