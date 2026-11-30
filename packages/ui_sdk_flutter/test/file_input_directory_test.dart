import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:saf/saf.dart';
import 'package:ui_sdk_flutter/src/file_input_directory_io.dart';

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
}
