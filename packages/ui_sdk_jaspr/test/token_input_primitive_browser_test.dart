@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient('an authored token input renders tokens and submits text', (
    tester,
  ) async {
    late TokenInputApi api;
    tester.pumpComponent(
      form(id: 'form', [
        SdkPrimitive(
          definition: tokenInputPrimitive,
          options: const SdkTokenInputOptions.declarative(
            id: 'msg',
            name: 'msg',
            defaultValue: [TokenText('Hi ')],
          ),
          builder: (instance) {
            api = instance.api;
            return const SdkTokenInputPart();
          },
        ),
      ]),
    );
    await pumpEventQueue();
    final owner = web.document.getElementById('form') as web.HTMLFormElement;
    expect(web.FormData(owner).get('msg') as String?, 'Hi ');
    expect(
      api.controller.agentActions()['insert']!([
        [
          {'type': 'user', 'value': 'ada', 'label': '@Ada'},
        ],
      ]),
      isTrue,
    );
    await pumpEventQueue();
    expect(web.document.getElementById('msg')!.textContent, contains('@Ada'));
    expect(web.FormData(owner).get('msg') as String?, api.controller.text);
  });
}
