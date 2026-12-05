@TestOn('browser')
library;

import 'dart:async';

import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  testClient(
    'a click on a disabled or pending command is canceled, so one rendered as a link stays put',
    (tester) async {
      final c = CommandController(const [
        CommandItem('calendar', 'Calendar'),
        CommandItem('calculator', 'Calculator', disabled: true),
      ], onAction: (_) => Completer<void>().future);
      tester.pumpComponent(
        SdkCommand(id: 'c', label: 'Commands', controller: c),
      );
      await pumpEventQueue();
      bool click(String value) {
        final event = web.MouseEvent(
          'click',
          web.MouseEventInit(bubbles: true, cancelable: true),
        );
        web.document.getElementById('c-command-$value')!.dispatchEvent(event);
        return event.defaultPrevented;
      }

      expect(click('calculator'), isTrue);
      expect(click('calendar'), isFalse);
      await pumpEventQueue();
      expect(c.pending('calendar'), isTrue);
      expect(click('calendar'), isTrue);
    },
  );
}
