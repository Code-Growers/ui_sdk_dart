import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:saf/saf.dart';
import 'package:ui_sdk_flutter/src/file_input_directory_io.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart' show SdkNativeFile;

const tree = 'content://example/tree/selected';

class _Provider extends Fake implements Saf {
  var reads = 0;

  @override
  Future<SafDocumentFile?> stat(String uri) async => const SafDocumentFile(
    uri: tree,
    name: 'Documents',
    isDir: true,
    length: 0,
    lastModified: 0,
  );

  @override
  Stream<SafWalkEntry> walk(String dirUri) => Stream.fromIterable(const [
    SafWalkEntry(
      file: SafDocumentFile(
        uri: '$tree/document/sub',
        name: 'sub',
        isDir: true,
        length: 0,
        lastModified: 0,
      ),
      relativePath: 'sub',
    ),
    SafWalkEntry(
      file: SafDocumentFile(
        uri: '$tree/document/report',
        name: 'report.txt',
        isDir: false,
        length: 5,
        lastModified: 0,
        mimeType: 'text/plain',
      ),
      relativePath: 'sub/report.txt',
    ),
  ]);

  @override
  Future<Stream<Uint8List>> readFileStream(
    String uri, {
    int? start,
    int bufferSize = 4194304,
  }) async {
    reads++;
    final bytes = 'hello'.codeUnits.skip(start ?? 0).toList();
    return Stream.fromIterable([
      Uint8List.fromList(bytes.take(2).toList()),
      Uint8List.fromList(bytes.skip(2).toList()),
    ]);
  }
}

/// A provider whose documents report no size, with the given [entries].
class _Unmeasured extends _Provider {
  _Unmeasured(this.entries, {this.root = 'Documents'});

  final List<(String name, String path)> entries;
  final String root;
  var chunks = 0;

  @override
  Future<SafDocumentFile?> stat(String uri) async => SafDocumentFile(
    uri: tree,
    name: root,
    isDir: true,
    length: 0,
    lastModified: 0,
  );

  @override
  Stream<SafWalkEntry> walk(String dirUri) => Stream.fromIterable([
    for (final (name, path) in entries)
      SafWalkEntry(
        file: SafDocumentFile(
          uri: '$tree/document/$path',
          name: name,
          isDir: false,
          length: 0,
          lastModified: 0,
        ),
        relativePath: path,
      ),
  ]);

  /// Never ends, unless its name says it is small.
  @override
  Future<Stream<Uint8List>> readFileStream(
    String uri, {
    int? start,
    int bufferSize = 4194304,
  }) async => uri.endsWith('small')
      ? Stream.value(Uint8List(30))
      : () async* {
          while (true) {
            chunks++;
            yield Uint8List(10);
          }
        }();
}

void main() {
  test(
    'Android directory walking keeps provider files lazy and streams ranges',
    () async {
      final provider = _Provider();
      final files = await readAndroidDirectory(Uri.parse(tree), provider);
      final file = files.single;
      expect(file.name, 'report.txt');
      expect(file.relativePath, 'Documents/sub/report.txt');
      expect(file.type, 'text/plain');
      expect(file.size, 5);
      expect(provider.reads, 0);
      final chunks = await file.handle.openRead(1, 4).toList();
      expect(chunks.expand((chunk) => chunk), 'ell'.codeUnits);
      expect(await file.handle.readAsString(), 'hello');
      expect(provider.reads, 2);
    },
  );

  test('a file-system directory gives files that read from disk', () async {
    final root = await Directory.systemTemp.createTemp('sdk_files');
    addTearDown(() => root.delete(recursive: true));
    final folder = await Directory('${root.path}/Reports').create();
    await Directory('${folder.path}/2026').create();
    final note = File('${folder.path}/2026/note.txt');
    await note.writeAsString('hello world');
    final files = await readSelectedDirectory(folder.uri);
    expect(files, hasLength(1));
    final file = files.single;
    expect(file.name, 'note.txt');
    expect(file.relativePath, 'Reports/2026/note.txt');
    expect(file.type, 'text/plain');
    expect(file.size, 11);
    final handle = file.handle;
    expect(handle.path, note.path);
    expect(handle.mimeType, 'text/plain');
    expect(await handle.readAsString(), 'hello world');
    expect(
      utf8.decode(await handle.openRead(6, 11).expand((c) => c).toList()),
      'world',
    );
    final copy = '${root.path}/copy.txt';
    await handle.saveTo(copy);
    expect(await File(copy).readAsString(), 'hello world');
  });

  test('a file made from data reads its bytes and ranges', () async {
    final file = SdkNativeFile.fromData(
      Uint8List.fromList(utf8.encode('abcdef')),
      name: 'letters.txt',
      mimeType: 'text/plain',
    );
    expect(file.name, 'letters.txt');
    expect(file.path, isNull);
    expect(await file.length(), 6);
    expect(await file.readAsString(), 'abcdef');
    expect(
      utf8.decode(await file.openRead(2, 4).expand((c) => c).toList()),
      'cd',
    );
    await expectLater(file.openRead(-1).toList(), throwsRangeError);
  });

  test('measuring a document stops once it is too large', () async {
    final provider = _Unmeasured([('a', 'a'), ('small', 'small')]);
    final files = await readAndroidDirectory(
      Uri.parse(tree),
      provider,
      maxSize: 45,
    );
    expect(files.first.size, 50);
    expect(provider.chunks, lessThan(8));
    expect(files.last.size, 30);
    expect(await files.last.handle.length(), 30);
  });

  test('a directory read has a limit without a maximum size too', () async {
    await expectLater(
      readAndroidDirectory(
        Uri.parse(tree),
        _Unmeasured([('a', 'a')]),
        measureLimit: 1000,
      ),
      throwsA(isA<FileSystemException>()),
    );
    final small = _Unmeasured([
      for (var i = 0; i < 4; i++) ('small', '$i/small'),
    ]);
    expect(
      await readAndroidDirectory(Uri.parse(tree), small, entryLimit: 4),
      hasLength(4),
    );
    await expectLater(
      readAndroidDirectory(Uri.parse(tree), small, entryLimit: 3),
      throwsA(isA<FileSystemException>()),
    );
  });

  test('document names and paths stay inside the directory', () async {
    final files = await readAndroidDirectory(
      Uri.parse(tree),
      _Unmeasured([
        ('../../small', 'sub/../../small'),
        ('..', '../../..'),
        (r'a\small', r'../a\small'),
        ('a//small', 'a//small'),
        ('small', 'sub//./small'),
      ], root: '../up'),
      maxSize: 100,
    );
    expect(files.map((f) => (f.name, f.relativePath)), [
      ('.._.._small', '.._up/sub/.._.._small'),
      ('__', '.._up/__/__/__'),
      ('a_small', '.._up/__/a_small'),
      ('a__small', '.._up/a__small'),
      ('small', '.._up/sub/_/_/small'),
    ]);
  });
}
