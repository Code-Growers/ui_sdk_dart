import 'file_input.dart';
import 'observation.dart';
import 'primitive.dart';
import 'primitive_schema.dart';

/// Options for a typed file input whose files carry a [T] handle: a browser
/// `File` in Jaspr or an `XFile` in Flutter.
class SdkFileInputOptions<T> {
  /// Renders [controller]'s files.
  const SdkFileInputOptions({
    required this.id,
    required FileInputController<T> this.controller,
    this.label = 'Files',
    this.name,
    this.form,
    this.capture,
  }) : accept = '',
       multiple = false,
       directory = false,
       disabled = false,
       required = false,
       maxFiles = null,
       maxSize = null,
       minSize = null,
       value = null,
       defaultValue = const [],
       onValueChange = null,
       onReject = null,
       validate = null;

  /// A non-null [value] gives ownership of the files to the caller.
  const SdkFileInputOptions.declarative({
    required this.id,
    this.label = 'Files',
    this.accept = '',
    this.multiple = false,
    this.directory = false,
    this.disabled = false,
    this.required = false,
    this.maxFiles,
    this.maxSize,
    this.minSize,
    this.value,
    this.defaultValue = const [],
    this.onValueChange,
    this.onReject,
    this.validate,
    this.name,
    this.form,
    this.capture,
  }) : controller = null;

  /// The native input's id; other part ids derive from it.
  final String id;
  final FileInputController<T>? controller;
  final String label, accept;
  final String? name, form, capture;
  final bool multiple, directory, disabled, required;
  final int? maxFiles, maxSize, minSize;
  final List<SdkFile<T>>? value;
  final List<SdkFile<T>> defaultValue;
  final void Function(FileInputChange<T> change)? onValueChange;
  final void Function(List<FileRejection<T>> rejected, FileInputReason reason)?
  onReject;
  final String? Function(SdkFile<T> file, List<SdkFile<T>> accepted)? validate;

  // Built here so the controller keeps the handle type of these options.
  FileInputController<T> _create(
    List<SdkFile<Object?>>? keep,
    SdkFileInputOptions<Object?> Function() latest,
  ) => FileInputController<T>(
    accept: accept,
    multiple: multiple,
    directory: directory,
    disabled: disabled,
    required: required,
    maxFiles: maxFiles,
    maxSize: maxSize,
    minSize: minSize,
    initial: value ?? keep?.cast<SdkFile<T>>() ?? defaultValue,
    controlled: value != null,
    validate: validate,
    onChange: (change) => switch (latest()) {
      final SdkFileInputOptions<T> o => o.onValueChange?.call(change),
      _ => null,
    },
    onReject: (rejected, reason) => switch (latest()) {
      final SdkFileInputOptions<T> o => o.onReject?.call(rejected, reason),
      _ => null,
    },
  );

  bool _receive(
    FileInputController<Object?> controller,
    Iterable<SdkFile<Object?>> files,
    FileInputReason reason,
  ) =>
      controller is FileInputController<T> &&
      files.every((file) => file is SdkFile<T>) &&
      controller.receive(files.cast<SdkFile<T>>(), reason: reason);

  void _sync(FileInputController<Object?> controller) {
    if ((value, controller) case (
      final value?,
      final FileInputController<T> typed,
    )) {
      typed.syncValue(value);
    }
  }
}

typedef FileInputItemState = ({
  String id,
  String name,
  String path,
  String type,
  int size,
  String sizeLabel,
  int index,
  bool active,
  void Function() focus,
});

typedef FileInputParts = ({
  PrimitiveSlot<void, ({String id, bool disabled, bool missing, int count})>
  root,
  PrimitiveSlot<
    void,
    ({
      String id,
      String accept,
      bool multiple,
      bool directory,
      String? capture,
      String? name,
      String? form,
      bool required,
      bool disabled,
      int pickerRequest,
    })
  >
  input,
  PrimitiveSlot<void, ({String id, bool disabled, void Function() press})>
  trigger,
  PrimitiveSlot<
    void,
    ({
      bool disabled,
      bool Function(Iterable<String> types) accepts,
      bool Function(Iterable<SdkFile<Object?>> files) drop,
      bool Function(Iterable<SdkFile<Object?>> files) paste,
    })
  >
  dropzone,
  PrimitiveSlot<void, ({String id, int count, int activeIndex})> list,
  PrimitiveSlot<String, FileInputItemState> item,
  PrimitiveSlot<String, ({String label, bool disabled, bool Function() press})>
  itemRemove,
});

class FileInputApi {
  FileInputApi._(this._context) {
    SdkFileInputOptions<Object?>? previous;
    void bind(SdkFileInputOptions<Object?> options) {
      final old = previous;
      previous = options;
      if (options.controller case final supplied?) {
        _use(supplied);
      } else if (old == null ||
          old.controller != null ||
          old.runtimeType != options.runtimeType ||
          (old.value == null) != (options.value == null) ||
          old.accept != options.accept ||
          old.multiple != options.multiple ||
          old.directory != options.directory ||
          old.disabled != options.disabled ||
          old.required != options.required ||
          old.maxFiles != options.maxFiles ||
          old.maxSize != options.maxSize ||
          old.minSize != options.minSize) {
        _use(
          options._create(old == null ? null : _controller.value, () {
            return _context.options;
          }),
        );
      } else {
        options._sync(_controller);
      }
      _context.notifyListeners();
    }

    bind(_context.options);
    _context.onOptions(bind);
    _context.onDispose(() => _detach?.call());
  }

  final PrimitiveContext<SdkFileInputOptions<Object?>, List<String>> _context;
  late FileInputController<Object?> _controller;
  void Function()? _detach;

  /// The controller, typed with the options' file handle.
  FileInputController<Object?> get controller => _controller;
  SdkFileInputOptions<Object?> get options => _context.options;
  String get id => options.id;
  bool get disabled => _controller.disabled || _context.formDisabled;

  /// Restores the default files when the owning form resets.
  void reset() {
    if (_context.mounted) _controller.reset();
  }

  void _use(FileInputController<Object?> next) {
    if (_detach != null && identical(next, _controller)) return;
    _detach?.call();
    _controller = next;
    _detach = _context.listenTo(next, () {
      if (!_context.setState(_paths(next))) _context.notifyListeners();
    });
    _context.setState(_paths(next));
  }

  static List<String> _paths(FileInputController<Object?> c) =>
      List.unmodifiable(c.value.map((f) => f.relativePath));

  int _indexOf(String path) =>
      _controller.value.indexWhere((f) => f.relativePath == path);

  FileInputItemState _item(String path) {
    final c = _controller, index = _indexOf(path);
    final file = index < 0 ? null : c.value[index];
    return (
      id: '$id-file-$index',
      name: file?.name ?? path,
      path: path,
      type: file?.type ?? '',
      size: file?.size ?? 0,
      sizeLabel: formatFileSize(file?.size ?? 0),
      index: index,
      active: index >= 0 && index == c.activeIndex,
      focus: () {
        if (_context.mounted && index >= 0) c.focusItem(index);
      },
    );
  }

  bool _receive(Iterable<SdkFile<Object?>> files, FileInputReason reason) =>
      _context.mounted &&
      !disabled &&
      options._receive(_controller, files, reason);
}

final fileInputPrimitive =
    PrimitiveDefinition<
      SdkFileInputOptions<Object?>,
      List<String>,
      FileInputApi,
      FileInputParts
    >(
      name: 'fileInput',
      schema: primitiveSchemas['fileInput']!,
      initial: (options) => List.unmodifiable(
        (options.controller?.value ?? options.value ?? options.defaultValue)
            .map((f) => f.relativePath),
      ),
      api: FileInputApi._,
      observedKey: 'value',
      agentActions: (_, api) => api.disabled
          ? const <String, AgentMethod>{}
          : api.controller.agentActions(),
      parts: (_, api) => (
        root: PrimitiveSlot(
          (_) => (
            id: '${api.id}-root',
            disabled: api.disabled,
            missing: api.controller.missing,
            count: api.controller.value.length,
          ),
        ),
        input: PrimitiveSlot(
          (_) => (
            id: api.id,
            accept: api.controller.accept.join(','),
            multiple: api.controller.multiple,
            directory: api.controller.directory,
            capture: api.options.capture,
            name: api.options.name,
            form: api.options.form,
            required: api.controller.required,
            disabled: api.disabled,
            pickerRequest: api.controller.pickerRequest,
          ),
        ),
        trigger: PrimitiveSlot(
          (_) => (
            id: '${api.id}-trigger',
            disabled: api.disabled,
            press: () {
              if (api._context.mounted && !api.disabled) {
                api.controller.openPicker();
              }
            },
          ),
        ),
        dropzone: PrimitiveSlot(
          (_) => (
            disabled: api.disabled,
            accepts: (types) =>
                !api.disabled && api.controller.acceptsDrag(types),
            drop: (files) => api._receive(files, FileInputReason.drop),
            paste: (files) => api._receive(files, FileInputReason.paste),
          ),
        ),
        list: PrimitiveSlot(
          (_) => (
            id: '${api.id}-list',
            count: api.controller.value.length,
            activeIndex: api.controller.activeIndex,
          ),
        ),
        item: PrimitiveSlot(api._item),
        itemRemove: PrimitiveSlot(
          (path) => (
            label: 'Remove ${api._item(path).name}',
            disabled: api.disabled,
            press: () {
              if (!api._context.mounted || api.disabled) return false;
              final index = api._indexOf(path);
              return index >= 0 &&
                  api.controller.remove(
                    api.controller.value[index],
                    reason: FileInputReason.remove,
                  );
            },
          ),
        ),
      ),
    );
