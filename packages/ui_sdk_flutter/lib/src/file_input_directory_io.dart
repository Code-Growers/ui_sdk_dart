import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:cross_file/cross_file.dart';
import 'package:file_picker/file_picker.dart';
import 'package:mime/mime.dart';
import 'package:saf/saf.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

Future<List<SdkFile<XFile>>> pickInputDirectory() async {
  final uri = await FilePicker.pickDirectory();
  return uri == null ? [] : readSelectedDirectory(uri);
}

Future<List<SdkFile<XFile>>> readSelectedDirectory(Uri uri) async {
  if (Platform.isAndroid && uri.scheme == 'content')
    return readAndroidDirectory(uri, Saf());
  if (uri.scheme != 'file')
    throw UnsupportedError('Supply a picker for this directory URI.');
  final folder = Directory.fromUri(uri), result = <SdkFile<XFile>>[];
  final base =
      folder.uri.pathSegments.where((s) => s.isNotEmpty).lastOrNull ?? '';
  await for (final entry in folder.list(recursive: true, followLinks: false)) {
    if (entry is! File) continue;
    final file = XFile(entry.path);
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

Future<List<SdkFile<XFile>>> readAndroidDirectory(Uri uri, Saf provider) async {
  final tree = uri.toString();
  final root = await provider.stat(tree);
  if (root == null || !root.isDir)
    throw FileSystemException('Unable to read the selected directory', tree);
  final files = <SdkFile<XFile>>[];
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
class _AndroidDocument extends XFile {
  _AndroidDocument(this.provider, this.document)
    : super(document.uri, mimeType: document.mimeType);

  final Saf provider;
  final SafDocumentFile document;
  int? _measuredLength;

  @override
  String get name => document.name;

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
    final offset = start ?? 0;
    if (offset < 0) throw RangeError.value(offset, 'start');
    if (end != null && end < offset) throw RangeError.value(end, 'end');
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
  Future<Uint8List> readAsBytes() async {
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in openRead()) {
      bytes.add(chunk);
    }
    return bytes.takeBytes();
  }

  @override
  Future<String> readAsString({Encoding encoding = utf8}) async =>
      encoding.decode(await readAsBytes());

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
