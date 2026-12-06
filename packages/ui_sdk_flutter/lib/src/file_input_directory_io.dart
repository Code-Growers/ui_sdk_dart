import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:mime/mime.dart';
import 'package:saf/saf.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'native_file.dart';

Future<List<SdkFile<SdkNativeFile>>> pickInputDirectory() async {
  final uri = await FilePicker.pickDirectory();
  return uri == null ? [] : readSelectedDirectory(uri);
}

Future<List<SdkFile<SdkNativeFile>>> readSelectedDirectory(Uri uri) async {
  if (Platform.isAndroid && uri.scheme == 'content') {
    return readAndroidDirectory(uri, Saf());
  }
  if (uri.scheme != 'file') {
    throw UnsupportedError('Supply a picker for this directory URI.');
  }
  final folder = Directory.fromUri(uri), result = <SdkFile<SdkNativeFile>>[];
  final base =
      folder.uri.pathSegments.where((s) => s.isNotEmpty).lastOrNull ?? '';
  await for (final entry in folder.list(recursive: true, followLinks: false)) {
    if (entry is! File) continue;
    final file = _IoFile(entry);
    final path = entry.uri.pathSegments
        .skip(folder.uri.pathSegments.where((s) => s.isNotEmpty).length)
        .join('/');
    result.add(
      SdkFile(
        handle: file,
        name: file.name,
        size: await entry.length(),
        type: lookupMimeType(file.name) ?? '',
        relativePath: base.isEmpty ? path : '$base/$path',
      ),
    );
  }
  return result;
}

Future<List<SdkFile<SdkNativeFile>>> readAndroidDirectory(
  Uri uri,
  Saf provider,
) async {
  final tree = uri.toString();
  final root = await provider.stat(tree);
  if (root == null || !root.isDir) {
    throw FileSystemException('Unable to read the selected directory', tree);
  }
  final files = <SdkFile<SdkNativeFile>>[];
  await for (final entry in provider.walk(tree)) {
    final document = entry.file;
    if (document.isDir) continue;
    final file = _AndroidDocument(provider, document);
    files.add(
      SdkFile(
        handle: file,
        name: file.name,
        size: await file.length(),
        type: file.mimeType ?? lookupMimeType(file.name) ?? '',
        relativePath: root.name.isEmpty
            ? entry.relativePath
            : '${root.name}/${entry.relativePath}',
      ),
    );
  }
  return files;
}

/// Keeps the provider-backed file lazy, including when an app streams it.
class _AndroidDocument extends SdkNativeFile {
  _AndroidDocument(this.provider, this.document);

  final Saf provider;
  final SafDocumentFile document;
  int? _measuredLength;

  @override
  String get name => document.name;

  @override
  String? get mimeType => document.mimeType;

  @override
  Future<DateTime> lastModified() async =>
      DateTime.fromMillisecondsSinceEpoch(document.lastModified);

  @override
  Future<int> length() async => document.length > 0
      ? document.length
      : _measuredLength ??= await openRead().fold<int>(
          0,
          (size, chunk) => size + chunk.length,
        );

  @override
  Stream<Uint8List> openRead([int? start, int? end]) async* {
    final offset = checkFileRange(start, end);
    if (end == offset) return;
    final stream = await provider.readFileStream(document.uri, start: start);
    if (end == null) {
      yield* stream;
      return;
    }
    var remaining = end - offset;
    await for (final chunk in stream) {
      if (chunk.length >= remaining) {
        yield Uint8List.sublistView(chunk, 0, remaining);
        return;
      }
      remaining -= chunk.length;
      yield chunk;
    }
  }

  @override
  Future<void> saveTo(String path) async {
    final sink = File(path).openWrite();
    try {
      await sink.addStream(openRead());
    } finally {
      await sink.close();
    }
  }
}

/// A file on the file system.
class _IoFile extends SdkNativeFile {
  _IoFile(this.file);

  final File file;

  @override
  String get name => file.uri.pathSegments.last;

  @override
  String? get mimeType => lookupMimeType(file.path);

  @override
  String get path => file.path;

  @override
  Future<int> length() => file.length();

  @override
  Future<DateTime> lastModified() => file.lastModified();

  @override
  Stream<Uint8List> openRead([int? start, int? end]) => file
      .openRead(checkFileRange(start, end), end)
      .map((chunk) => chunk is Uint8List ? chunk : Uint8List.fromList(chunk));

  @override
  Future<Uint8List> readAsBytes() => file.readAsBytes();

  @override
  Future<void> saveTo(String path) => file.copy(path);
}
