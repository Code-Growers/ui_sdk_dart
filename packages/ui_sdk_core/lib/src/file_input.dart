import 'observation.dart';
import 'change_request.dart';
import 'dart:math' as math;
import 'package:intl/intl.dart';
import 'controller.dart';

enum FileInputReason { picker, drop, paste, remove, reset, imperative }

class SdkFile<T> {
  const SdkFile({
    required this.handle,
    required this.name,
    required this.size,
    this.type = '',
    String? relativePath,
  }) : relativePath = relativePath ?? name;
  final T handle;
  final String name, type, relativePath;
  final int size;
}

typedef FileRejection<T> = ({SdkFile<T> file, List<String> reasons});

class FileInputChange<T>
    extends ValueChange<List<SdkFile<T>>, FileInputReason> {
  FileInputChange(
    super.value,
    super.reason,
    this.added,
    this.removed,
    this.rejected,
  );
  final List<SdkFile<T>> added, removed;
  final List<FileRejection<T>> rejected;
}

const _types = <String, List<String>>{
  '.pdf': ['application/pdf'],
  '.png': ['image/png'],
  '.jpg': ['image/jpeg'],
  '.jpeg': ['image/jpeg'],
  '.gif': ['image/gif'],
  '.webp': ['image/webp'],
  '.svg': ['image/svg+xml'],
  '.txt': ['text/plain'],
  '.md': ['text/markdown', 'text/x-markdown'],
  '.csv': ['text/csv', 'application/vnd.ms-excel'],
  '.json': ['application/json'],
  '.zip': ['application/zip', 'application/x-zip-compressed'],
  '.mp4': ['video/mp4'],
  '.mp3': ['audio/mpeg'],
};
String formatFileSize(int bytes, {String locale = 'en'}) {
  var size = bytes.toDouble(), unit = 0;
  const units = ['bytes', 'kB', 'MB', 'GB', 'TB'];
  while (size.round() >= 1000 && unit < units.length - 1) {
    size /= 1000;
    unit++;
  }
  final format = NumberFormat.decimalPattern(locale)
    ..maximumFractionDigits = unit > 0 && size < 10 ? 1 : 0;
  return '${format.format(size)} ${bytes == 1 ? 'byte' : units[unit]}';
}

class FileInputController<T> with ControllerNotifications {
  FileInputController({
    String accept = '',
    bool multiple = false,
    this.directory = false,
    this.disabled = false,
    this.required = false,
    this.maxFiles,
    this.maxSize,
    this.minSize,
    Iterable<SdkFile<T>> initial = const [],
    this.controlled = false,
    this.validate,
    this.onChange,
    this.onReject,
    this.announcement,
  }) : accept = List.unmodifiable(
         accept
             .split(',')
             .map((s) => s.trim().toLowerCase())
             .where((s) => s.isNotEmpty),
       ),
       multiple = directory || multiple,
       _initial = List.unmodifiable(initial) {
    _value = _initial;
  }
  final List<String> accept;
  final bool multiple, directory, disabled, required, controlled;
  final int? maxSize, minSize, maxFiles;
  final String? Function(SdkFile<T>, List<SdkFile<T>> accepted)? validate;
  final void Function(FileInputChange<T>)? onChange;
  final void Function(List<FileRejection<T>>, FileInputReason)? onReject;
  final String? Function(FileInputChange<T>)? announcement;
  final List<SdkFile<T>> _initial;
  late List<SdkFile<T>> _value;
  List<SdkFile<T>> get value => _value;
  String? message;
  bool get missing => required && !disabled && value.isEmpty;
  late final _latest = LatestValue<List<SdkFile<T>>>(() => _value);
  int get _room => _roomFor(value);
  int _roomFor(List<SdkFile<T>> value) => multiple
      ? math.max(0, (maxFiles ?? 0x7fffffff) - value.length)
      : math.min(1, maxFiles ?? 1);
  String _mime(String type) => type.split(';').first.trim().toLowerCase();
  bool _matches(String mime, String token) =>
      token == '*' ||
      token == '*/*' ||
      mime.isNotEmpty &&
          (token.endsWith('/*')
              ? mime.startsWith(token.substring(0, token.length - 1))
              : mime == token);
  bool accepts(SdkFile<T> file) =>
      accept.isEmpty ||
      accept.any(
        (token) => token.startsWith('.')
            ? file.name.toLowerCase().endsWith(token)
            : _matches(_mime(file.type), token),
      );
  bool acceptsDrag(Iterable<String> types) {
    if (types.length > _room) return false;
    return types.every((type) {
      final mime = _mime(type);
      return mime.isEmpty ||
          accept.isEmpty ||
          accept.any(
            (t) => t.startsWith('.')
                ? (_types[t]?.contains(mime) ?? true)
                : _matches(mime, t),
          );
    });
  }

  int _active = 0;
  int get activeIndex => value.isEmpty ? -1 : _active;
  void focusItem(int index) {
    if (index >= 0 && index < value.length && index != _active) {
      _active = index;
      notifyListeners();
    }
  }

  int _pickerRequest = 0;
  int get pickerRequest => _pickerRequest;
  void openPicker() {
    if (!disabled) {
      _pickerRequest++;
      notifyListeners();
    }
  }

  final _request = ChangeRequest();
  List<SdkFile<T>> get initialValue => _initial;
  void syncValue(Iterable<SdkFile<T>> files) => _request.sync(() {
    _latest.clear();
    _value = List.unmodifiable(files);
    _active = value.isEmpty ? 0 : _active.clamp(0, value.length - 1);
    notifyListeners();
  });

  String? _describe(FileInputChange<T> e) {
    if (e.reason == FileInputReason.reset) return null;
    String count(int n) => '$n ${n == 1 ? 'file' : 'files'}';
    return [
      if (e.added.isNotEmpty) '${count(e.added.length)} accepted.',
      if (e.rejected.isNotEmpty) '${count(e.rejected.length)} rejected.',
      if (e.removed.isNotEmpty && e.added.isEmpty)
        '${e.removed.length == 1 ? e.removed.first.name : count(e.removed.length)} removed.',
    ].join(' ');
  }

  bool _commit(
    List<SdkFile<T>> next,
    FileInputReason reason,
    List<SdkFile<T>> added,
    List<SdkFile<T>> removed,
    List<FileRejection<T>> rejected,
  ) {
    final e = FileInputChange<T>(
      List.unmodifiable(next),
      reason,
      List.unmodifiable(added),
      List.unmodifiable(removed),
      List.unmodifiable(rejected),
    );
    final value = _latest.value;
    final differs =
        next.length != value.length ||
        next.indexed.any((p) => p.$2.handle != value[p.$1].handle);
    final accepted = _request.run(
      () {
        if (differs) onChange?.call(e);
        if (rejected.isNotEmpty) onReject?.call(e.rejected, reason);
        return !e.cancelled;
      },
      () {
        message = announcement == null ? _describe(e) : announcement!(e);
        if (differs && !controlled) {
          syncValue(next);
        } else {
          if (differs) _latest.ask(e.value);
          notifyListeners();
        }
      },
    );
    return accepted && differs;
  }

  bool receive(
    Iterable<SdkFile<T>> files, {
    FileInputReason reason = FileInputReason.picker,
  }) {
    if (disabled) return false;
    final accepted = <SdkFile<T>>[], rejected = <FileRejection<T>>[];
    final value = _latest.value, room = _roomFor(value);
    for (final f in files) {
      final reasons = [
        if (!accepts(f)) 'file-type',
        if (maxSize != null && f.size > maxSize!) 'file-too-large',
        if (minSize != null && f.size < minSize!) 'file-too-small',
      ];
      if (reasons.isEmpty) {
        final custom = validate?.call(f, List.unmodifiable(accepted));
        if (custom != null && custom.isNotEmpty) {
          reasons.add(custom);
        } else if (accepted.length >= room) {
          reasons.add('too-many-files');
        }
      }
      if (reasons.isEmpty) {
        accepted.add(f);
      } else {
        rejected.add((file: f, reasons: List.unmodifiable(reasons)));
      }
    }
    final current = multiple || accepted.isEmpty ? value : <SdkFile<T>>[];
    final added = accepted
        .where((f) => !current.any((old) => old.handle == f.handle))
        .toList();
    final next = [...current, ...added];
    return _commit(
      next,
      reason,
      added,
      value.where((old) => !next.any((f) => f.handle == old.handle)).toList(),
      rejected,
    );
  }

  bool replace(
    Iterable<SdkFile<T>> files, {
    FileInputReason reason = FileInputReason.imperative,
  }) {
    final next = files.toList(), value = _latest.value;
    return _commit(
      next,
      reason,
      next.where((f) => !value.any((o) => o.handle == f.handle)).toList(),
      value.where((o) => !next.any((f) => f.handle == o.handle)).toList(),
      [],
    );
  }

  bool remove(
    SdkFile<T> f, {
    FileInputReason reason = FileInputReason.remove,
  }) =>
      !disabled &&
      _latest.value.any((v) => v.handle == f.handle) &&
      replace(_latest.value.where((v) => v.handle != f.handle), reason: reason);
  void bindObservation(
    ValueObservationBinding<List<String>> binding,
    ObservationRegistry? registry, {
    required String label,
    required bool Function() locked,
  }) {
    binding.bind(
      registry,
      this,
      component: 'file-input',
      key: 'value',
      label: label,
      read: () => value.map((f) => f.relativePath).toList(),
      write: (_) => false,
      locked: () => disabled || locked(),
      extraActions: agentActions,
    );
  }

  /// The agent actions of the observed field: open, clear, setValue,
  /// addFiles and removeFile.
  Map<String, AgentMethod> agentActions() {
    List<SdkFile<T>>? files(List<Object?> args) {
      if (args.length != 1 || args.single is! List) return null;
      final list = args.single as List;
      if (list.any((file) => file is! SdkFile<T>)) return null;
      return list.cast<SdkFile<T>>();
    }

    bool applied(bool Function() run) {
      final before = value;
      return run() && !identical(before, value);
    }

    return {
      'open': (args) {
        if (args.isNotEmpty) return false;
        openPicker();
        return true;
      },
      'clear': (args) => args.isEmpty && applied(clear),
      'setValue': (args) {
        final next = files(args);
        return next != null && applied(() => replace(next));
      },
      'addFiles': (args) {
        final next = files(args);
        return next != null &&
            applied(() => receive(next, reason: FileInputReason.imperative));
      },
      'removeFile': (args) {
        if (args.length != 1) return false;
        final item = args.first;
        final matches = value.where(
          (f) => item is SdkFile<T>
              ? f.handle == item.handle
              : f.relativePath == item,
        );
        return matches.length == 1 &&
            applied(
              () => remove(matches.single, reason: FileInputReason.imperative),
            );
      },
    };
  }

  bool reset() => replace(_initial, reason: FileInputReason.reset);
  bool clear() => replace([]);
}

// Files have no natural key, so each gets one the first time it's seen, kept
// for as long as the file lives.
final _fileKeys = Expando<String>('file keys');
var _fileCount = 0;

/// A key for a file that stays the same while the file lives, for lists keyed
/// by file.
String fileKey(Object file) => _fileKeys[file] ??= 'file-${++_fileCount}';
