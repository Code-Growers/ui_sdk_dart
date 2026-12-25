@TestOn('browser')
library;

import 'dart:js_interop_unsafe';

import 'package:test/test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

// Fakes of the File and Directory Entries API, as the upstream test uses.
JSObject _entry(String path, {required bool directory}) => JSObject()
  ..setProperty('isFile'.toJS, (!directory).toJS)
  ..setProperty('isDirectory'.toJS, directory.toJS)
  ..setProperty('fullPath'.toJS, path.toJS)
  ..setProperty('name'.toJS, path.split('/').last.toJS);

web.FileSystemEntry _file(String path) {
  final entry = _entry(path, directory: false)
    ..setProperty(
      'file'.toJS,
      ((JSFunction resolve, JSFunction _) {
        resolve.callAsFunction(
          null,
          web.File(['x'.toJS].toJS, path.split('/').last),
        );
      }).toJS,
    );
  return entry as web.FileSystemEntry;
}

// A folder whose reader returns its entries in batches, like Chromium's 100.
web.FileSystemEntry _folder(
  String path,
  List<web.FileSystemEntry> children, [
  int batch = 100,
]) {
  final entry = _entry(path, directory: true)
    ..setProperty(
      'createReader'.toJS,
      (() {
        var index = 0;
        return JSObject()..setProperty(
          'readEntries'.toJS,
          ((JSFunction resolve, JSFunction _) {
            final end = (index + batch).clamp(0, children.length);
            final slice = children.sublist(index.clamp(0, end), end);
            index = end;
            resolve.callAsFunction(null, slice.toJS);
          }).toJS,
        );
      }).toJS,
    );
  return entry as web.FileSystemEntry;
}

void main() {
  group('folders', () {
    test('reads every batch of a folder, not just the first', () async {
      final files = await readDroppedEntries([
        _folder('/photos', [
          for (var i = 0; i < 250; i++) _file('/photos/$i.jpg'),
        ]),
      ]);
      expect(files, hasLength(250));
    });

    test("walks nested folders and remembers each file's path", () async {
      final files = await readDroppedEntries([
        _folder('/docs', [
          _file('/docs/a.md'),
          _folder('/docs/sub', [_file('/docs/sub/b.md')]),
        ]),
      ]);
      expect(files.map((f) => f.relativePath), ['docs/a.md', 'docs/sub/b.md']);
    });

    test('stops at the limit and skips system files', () async {
      final files = await readDroppedEntries([
        _folder('/f', [
          _file('/f/.DS_Store'),
          for (var i = 0; i < 50; i++) _file('/f/$i'),
        ], 10),
      ], limit: 20);
      expect(files, hasLength(20));
      expect(files.any((f) => f.name == '.DS_Store'), isFalse);
    });

    test('stops after 10,000 entries that give no file', () async {
      final files = await readDroppedEntries([
        _folder('/f', [
          for (var i = 0; i < 9998; i++)
            i.isEven ? _file('/f/$i/.DS_Store') : _folder('/f/$i', const []),
          _file('/f/kept'),
          _file('/f/late'),
        ]),
      ]);
      expect(files.map((f) => f.name), ['kept']);
    });

    test('a folder that fails to read keeps what was read', () async {
      final broken =
          (_entry('/broken', directory: true)..setProperty(
                'createReader'.toJS,
                (() => JSObject()
                      ..setProperty(
                        'readEntries'.toJS,
                        ((JSFunction _, JSFunction reject) {
                          reject.callAsFunction(
                            null,
                            web.DOMException('gone', 'NotFoundError'),
                          );
                        }).toJS,
                      ))
                    .toJS,
              ))
              as web.FileSystemEntry;
      final errors = <Object>[];
      final files = await readDroppedEntries([
        _file('/a.txt'),
        broken,
        _file('/b.txt'),
      ], onError: errors.add);
      expect(files.map((f) => f.name), ['a.txt', 'b.txt']);
      expect(errors, hasLength(1));
    });
  });
}
