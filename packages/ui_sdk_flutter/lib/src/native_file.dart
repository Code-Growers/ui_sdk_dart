import 'dart:convert';
import 'dart:typed_data';

/// A file that [SdkFileInput] picked, read from a directory, or that an app
/// made with [SdkNativeFile.fromData].
///
/// It reads the same way on every platform: from the file system, from an
/// Android storage provider or from a browser `File`, without loading the
/// whole file until asked.
abstract class SdkNativeFile {
  /// Lets subclasses supply another source of file contents.
  const SdkNativeFile();

  /// A file held in memory, as tests and apps that make files use.
  factory SdkNativeFile.fromData(
    Uint8List bytes, {
    required String name,
    String? mimeType,
    DateTime? lastModified,
  }) = _DataFile;

  /// The file's name, without any directory.
  String get name;

  /// The file's media type when the platform reports one.
  String? get mimeType;

  /// Where the file is on the file system, when it has a path there.
  String? get path => null;

  /// The file's size in bytes.
  Future<int> length();

  /// When the file last changed.
  Future<DateTime> lastModified();

  /// The bytes from [start] up to [end], read in chunks.
  Stream<Uint8List> openRead([int? start, int? end]);

  /// All of the file's bytes.
  Future<Uint8List> readAsBytes() async {
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in openRead()) {
      bytes.add(chunk);
    }
    return bytes.takeBytes();
  }

  /// The file's contents decoded with [encoding].
  Future<String> readAsString({Encoding encoding = utf8}) async =>
      encoding.decode(await readAsBytes());

  /// Writes the file to [path], or downloads it under that name on the web.
  Future<void> saveTo(String path);

  @override
  String toString() => 'SdkNativeFile($name)';
}

/// Checks a requested byte range and returns its start.
int checkFileRange(int? start, int? end) {
  final offset = start ?? 0;
  if (offset < 0) throw RangeError.value(offset, 'start');
  if (end != null && end < offset) throw RangeError.value(end, 'end');
  return offset;
}

class _DataFile extends SdkNativeFile {
  _DataFile(
    this.bytes, {
    required this.name,
    this.mimeType,
    DateTime? lastModified,
  }) : _lastModified = lastModified ?? DateTime.now();

  final Uint8List bytes;
  @override
  final String name;
  @override
  final String? mimeType;
  final DateTime _lastModified;

  @override
  Future<int> length() async => bytes.length;

  @override
  Future<DateTime> lastModified() async => _lastModified;

  @override
  Stream<Uint8List> openRead([int? start, int? end]) async* {
    final offset = checkFileRange(start, end);
    yield Uint8List.sublistView(bytes, offset, end ?? bytes.length);
  }

  @override
  Future<Uint8List> readAsBytes() async => bytes;

  @override
  Future<void> saveTo(String path) =>
      throw UnsupportedError('Save a file made from data with your own code.');
}
