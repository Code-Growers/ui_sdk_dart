@TestOn('browser')
library;

import 'dart:js_interop';

import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/src/file_input_directory_web.dart';
import 'package:web/web.dart' as web;

web.HTMLInputElement? picker() =>
    web.document.querySelector('input[webkitdirectory]')
        as web.HTMLInputElement?;

void main() {
  test(
    'browser directory selection retains lazy file bytes and cleans up',
    () async {
      final selection = pickInputDirectory();
      final input = picker()!;
      expect(input.multiple, true);
      final transfer = web.DataTransfer();
      transfer.items.add(
        web.File(
          <JSAny>['hello'.toJS].toJS,
          'report.txt',
          web.FilePropertyBag(type: 'text/plain'),
        ),
      );
      input.files = transfer.files;
      input.dispatchEvent(web.Event('change'));
      final result = (await selection).single;
      expect(result.size, 5);
      expect(result.type, 'text/plain');
      expect(result.relativePath, 'report.txt');
      expect(await result.handle.readAsString(), 'hello');
      final chunks = await result.handle.openRead(1, 4).toList();
      expect(chunks.expand((part) => part), 'ell'.codeUnits);
      expect(picker(), isNull);
    },
  );

  test('browser directory cancellation removes the picker', () async {
    final selection = pickInputDirectory();
    picker()!.dispatchEvent(web.Event('cancel'));
    expect(await selection, isEmpty);
    expect(picker(), isNull);
  });
}
