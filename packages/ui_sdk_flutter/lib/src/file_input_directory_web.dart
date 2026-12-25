import 'dart:async';
import 'dart:js_interop';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:mime/mime.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:web/web.dart' as web;

import 'native_file.dart';

Future<List<SdkFile<SdkNativeFile>>> pickInputDirectory({int? maxSize}) async {
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..multiple = true
    ..setAttribute('hidden', '')
    ..setAttribute('webkitdirectory', '');
  final result = Completer<List<SdkFile<SdkNativeFile>>>();
  final change = ((web.Event _) {
    if (result.isCompleted) return;
    final selected = input.files;
    try {
      result.complete([
        if (selected != null)
          for (var index = 0; index < selected.length; index++)
            if (selected.item(index) case final file?)
              browserDirectoryFile(file),
      ]);
    } catch (error, stack) {
      result.completeError(error, stack);
    }
  }).toJS;
  final cancel = ((web.Event _) {
    if (!result.isCompleted) result.complete([]);
  }).toJS;
  input
    ..addEventListener('change', change)
    ..addEventListener('cancel', cancel);
  try {
    web.document.body!.appendChild(input);
    input.click();
    return await result.future;
  } finally {
    input
      ..removeEventListener('change', change)
      ..removeEventListener('cancel', cancel)
      ..remove();
  }
}

SdkFile<SdkNativeFile> browserDirectoryFile(web.File file) {
  final relative = file.webkitRelativePath;
  final type = file.type.isEmpty ? lookupMimeType(file.name) : file.type;
  return SdkFile(
    handle: _BrowserDirectoryFile(file, type),
    name: file.name,
    size: file.size,
    type: type ?? '',
    relativePath: relative.isEmpty ? file.name : relative,
  );
}

class _BrowserDirectoryFile extends SdkNativeFile {
  _BrowserDirectoryFile(this.file, this.mimeType);

  final web.File file;

  @override
  final String? mimeType;

  @override
  String get name => file.name;

  @override
  Future<int> length() async => file.size;

  @override
  Future<DateTime> lastModified() async =>
      DateTime.fromMillisecondsSinceEpoch(file.lastModified);

  static Future<Uint8List> _bytes(web.Blob blob) async =>
      (await blob.arrayBuffer().toDart).toDart.asUint8List();

  @override
  Future<Uint8List> readAsBytes() => _bytes(file);

  @override
  Stream<Uint8List> openRead([int? start, int? end]) async* {
    final offset = checkFileRange(start, end);
    final limit = math.min(end ?? file.size, file.size);
    for (var position = offset; position < limit; position += 1024 * 1024) {
      yield await _bytes(
        file.slice(position, math.min(position + 1024 * 1024, limit)),
      );
    }
  }

  @override
  Future<void> saveTo(String path) async {
    final url = web.URL.createObjectURL(file);
    final anchor = web.HTMLAnchorElement()
      ..href = url
      ..download = path
      ..setAttribute('hidden', '');
    try {
      web.document.body!.appendChild(anchor);
      anchor.click();
      await Future<void>.delayed(Duration.zero);
    } finally {
      anchor.remove();
      web.URL.revokeObjectURL(url);
    }
  }
}
