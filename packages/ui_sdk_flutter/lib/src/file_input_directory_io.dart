import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:mime/mime.dart';
import 'package:saf/saf.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'native_file.dart';

Future<List<SdkFile<SdkNativeFile>>> pickInputDirectory({int? maxSize}) async {
  final uri = await FilePicker.pickDirectory();
  return uri == null ? [] : readSelectedDirectory(uri, maxSize: maxSize);
}

Future<List<SdkFile<SdkNativeFile>>> readSelectedDirectory(
  Uri uri, {
  int? maxSize,
}) async {
  if (Platform.isAndroid && uri.scheme == 'content') {
    return readAndroidDirectory(uri, Saf(), maxSize: maxSize);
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

/// The files of an Android storage provider's tree.
///
/// A file whose provider doesn't report a size is read to measure it, up to
/// just past [maxSize], and [measureLimit] bytes for the whole tree. Throws
/// when the tree needs more, or has more than [entryLimit] entries.
Future<List<SdkFile<SdkNativeFile>>> readAndroidDirectory(
  Uri uri,
  Saf provider, {
  int? maxSize,
  int measureLimit = 1 << 30,
  int entryLimit = 100000,
}) async {
  final tree = uri.toString();
  final root = await provider.stat(tree);
  if (root == null || !root.isDir) {
    throw FileSystemException('Unable to read the selected directory', tree);
  }
  final files = <SdkFile<SdkNativeFile>>[];
  var entries = 0, unmeasured = measureLimit;
  await for (final entry in provider.walk(tree)) {
    if (++entries > entryLimit) {
      throw FileSystemException(
        'The selected directory has more than $entryLimit entries',
        tree,
      );
    }
    final document = entry.file;
    if (document.isDir) continue;
    final file = _AndroidDocument(provider, document);
    var size = document.length;
    if (size <= 0) {
      final tooLarge = maxSize != null && maxSize < unmeasured;
      size = await file.measure(tooLarge ? maxSize : unmeasured);
      if (!tooLarge && size > unmeasured) {
        throw FileSystemException(
          'Unable to determine the size of ${file.name}',
          tree,
        );
      }
      unmeasured = math.max(0, unmeasured - size);
    }
    files.add(
      SdkFile(
        handle: file,
        name: file.name,
        size: size,
        type: file.mimeType ?? lookupMimeType(file.name) ?? '',
        relativePath: _relativePath(root.name, entry),
      ),
    );
  }
  return files;
}

/// [name] as one path segment. Providers name their documents freely, so this
/// takes out separators and names that stand for another folder.
String _segment(String name) => switch (name) {
  '' || '.' => '_',
  '..' => '__',
  _ => name.replaceAll(RegExp(r'[/\\\x00]'), '_'),
};

/// The path of [entry] below [root], ending in its document's name.
String _relativePath(String root, SafWalkEntry entry) {
  final path = entry.relativePath, name = entry.file.name;
  final folders = path.endsWith('/$name')
      ? path.substring(0, path.length - name.length - 1)
      : path == name || !path.contains('/')
      ? ''
      : path.substring(0, path.lastIndexOf('/'));
  return [
    if (root.isNotEmpty) root,
    if (folders.isNotEmpty) ...folders.split('/'),
    name,
  ].map(_segment).join('/');
}

/// Keeps the provider-backed file lazy, including when an app streams it.
class _AndroidDocument extends SdkNativeFile {
  _AndroidDocument(this.provider, this.document);

  final Saf provider;
  final SafDocumentFile document;
  int? _measuredLength;

  @override
  String get name => _segment(document.name);

  @override
  String? get mimeType => document.mimeType;

  @override
  Future<DateTime> lastModified() async =>
      DateTime.fromMillisecondsSinceEpoch(document.lastModified);

  /// The bytes in the document, read until they pass [limit].
  Future<int> measure(int limit) async {
    var size = 0;
    await for (final chunk in openRead()) {
      size += chunk.length;
      if (size > limit) return size;
    }
    return _measuredLength = size;
  }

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
