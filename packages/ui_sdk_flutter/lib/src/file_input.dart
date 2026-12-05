import 'controller_form_field.dart';
import 'field.dart' show SdkFieldSet;
import 'primitive.dart' show SdkObservationScope;
import 'dart:async';
import 'package:cross_file/cross_file.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:mime/mime.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'control.dart';
import 'file_input_directory_stub.dart'
    if (dart.library.io) 'file_input_directory_io.dart'
    if (dart.library.js_interop) 'file_input_directory_web.dart';

typedef NativeFileInputController = FileInputController<XFile>;

class SdkFileInput extends StatefulWidget {
  const SdkFileInput({
    super.key,
    required this.controller,
    this.observe = true,
    required this.label,
    this.pickLabel = 'Choose files',
    this.removeLabel = 'Remove',
    this.onPick,
    this.onPickError,
    this.onSaved,
    this.validator,
    this.requiredMessage = "Choose a file.",
  });

  /// Registers the field for agent observation. A typed primitive that hosts
  /// the field observes it instead.
  final bool observe;
  final FileInputController<XFile> controller;
  final String label, pickLabel, removeLabel, requiredMessage;
  final FormFieldSetter<List<SdkFile<XFile>>>? onSaved;
  final FormFieldValidator<List<SdkFile<XFile>>>? validator;
  final Future<List<SdkFile<XFile>>> Function()? onPick;
  final void Function(Object error)? onPickError;
  @override
  State<SdkFileInput> createState() => _FileState();
}

class _FileState extends State<SdkFileInput> {
  FileInputController<XFile> get c => widget.controller;
  final trigger = FocusNode();
  final field = GlobalKey<FormFieldState<List<SdkFile<XFile>>>>();
  bool resetting = false;
  final nodes = <XFile, FocusNode>{};
  final observation = ValueObservationBinding<List<String>>();
  int request = 0;
  bool picking = false;
  String? error;
  Future<List<SdkFile<XFile>>> nativePick(
    FileInputController<XFile> owner,
  ) async {
    if (owner.directory) return pickInputDirectory();
    final exts = owner.accept
        .where((s) => s.startsWith('.') && s.length > 1)
        .map((s) => s.substring(1))
        .toList();
    final filtered = exts.isNotEmpty && exts.length == owner.accept.length;
    final type = filtered ? FileType.custom : FileType.any,
        extensions = filtered ? exts : null;
    final files = owner.multiple
        ? await FilePicker.pickFiles(type: type, allowedExtensions: extensions)
        : [
            if (await FilePicker.pickFile(
                  type: type,
                  allowedExtensions: extensions,
                )
                case final f?)
              f,
          ];
    final result = <SdkFile<XFile>>[];
    for (final f in files) {
      final file = f.xFile, size = await f.length();
      if (size == null)
        throw StateError('Unable to determine the size of ${f.name}.');
      result.add(
        SdkFile(
          handle: file,
          name: f.name,
          size: size,
          type: file.mimeType ?? lookupMimeType(f.name) ?? '',
        ),
      );
    }
    return result;
  }

  Future<void> pick() async {
    if (picking || c.disabled || SdkFieldSet.disabledOf(context)) return;
    final owner = c;
    setState(() {
      picking = true;
      error = null;
    });
    try {
      final files = await (widget.onPick?.call() ?? nativePick(owner));
      if (mounted && owner == c && files.isNotEmpty) owner.receive(files);
    } catch (e) {
      if (mounted && owner == c) {
        error = e.toString();
        widget.onPickError?.call(e);
      }
    } finally {
      if (mounted) setState(() => picking = false);
    }
  }

  void update() {
    if (!resetting && !identical(field.currentState?.value, c.value))
      field.currentState?.didChange(c.value);
    if (request != c.pickerRequest) {
      request = c.pickerRequest;
      unawaited(pick());
    }
    setState(() {});
  }

  @override
  void initState() {
    super.initState();
    request = c.pickerRequest;
    c.addListener(update);
  }

  @override
  void didUpdateWidget(SdkFileInput old) {
    super.didUpdateWidget(old);
    if (old.controller != c) {
      old.controller.removeListener(update);
      request = c.pickerRequest;
      c.addListener(update);
      error = null;
    }
  }

  @override
  void dispose() {
    observation.dispose();
    c.removeListener(update);
    trigger.dispose();
    for (final n in nodes.values) n.dispose();
    super.dispose();
  }

  void remove(int index) {
    if (SdkFieldSet.disabledOf(context)) return;
    final f = c.value[index];
    if (!c.remove(f)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || c.value.any((s) => s.handle == f.handle)) return;
      if (c.value.isEmpty) {
        trigger.requestFocus();
      } else {
        nodes[c.value[index.clamp(0, c.value.length - 1)].handle]
            ?.requestFocus();
      }
    });
  }

  Widget item(int i, SdkFile<XFile> file) {
    final node = nodes.putIfAbsent(file.handle, FocusNode.new);
    return Focus(
      key: ObjectKey(file.handle),
      focusNode: node,
      skipTraversal: c.activeIndex != i,
      onFocusChange: (focused) {
        if (focused && mounted) c.focusItem(i);
      },
      onKeyEvent: (_, e) {
        if (!node.hasPrimaryFocus || e is KeyUpEvent)
          return KeyEventResult.ignored;
        final kb = HardwareKeyboard.instance;
        if (kb.isAltPressed || kb.isControlPressed || kb.isMetaPressed)
          return KeyEventResult.ignored;
        final k = e.logicalKey,
            rtl = Directionality.of(context) == TextDirection.rtl;
        if (k == LogicalKeyboardKey.delete ||
            k == LogicalKeyboardKey.backspace) {
          remove(i);
          return KeyEventResult.handled;
        }
        final next = {
          LogicalKeyboardKey.arrowUp: i - 1,
          LogicalKeyboardKey.arrowDown: i + 1,
          LogicalKeyboardKey.arrowLeft: i + (rtl ? 1 : -1),
          LogicalKeyboardKey.arrowRight: i + (rtl ? -1 : 1),
          LogicalKeyboardKey.home: 0,
          LogicalKeyboardKey.end: c.value.length - 1,
        }[k];
        if (next == null) return KeyEventResult.ignored;
        nodes[c.value[next.clamp(0, c.value.length - 1)].handle]
            ?.requestFocus();
        return KeyEventResult.handled;
      },
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text('${file.relativePath} (${formatFileSize(file.size)})'),
          SdkActionControl(
            button: true,
            label: '${widget.removeLabel} ${file.name}',
            activate: c.disabled || SdkFieldSet.disabledOf(context)
                ? null
                : () => remove(i),
            child: Text(widget.removeLabel),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    c.bindObservation(
      observation,
      widget.observe
          ? SdkObservationScope.of(context, placement: observation)
          : null,
      label: widget.label,
      locked: () => picking || SdkFieldSet.disabledOf(context),
    );
    final handles = c.value.map((v) => v.handle).toSet();
    nodes.removeWhere((key, node) {
      if (handles.contains(key)) return false;
      node.dispose();
      return true;
    });
    final disabled = c.disabled || SdkFieldSet.disabledOf(context);
    return ControllerFormField<List<SdkFile<XFile>>>(
      key: field,
      readValue: () => c.value,
      enabled: !disabled,
      validator: (_) => disabled
          ? null
          : c.required && c.value.isEmpty
          ? widget.requiredMessage
          : widget.validator?.call(c.value),
      onSaved: (_) => widget.onSaved?.call(c.value),
      resetController: () {
        resetting = true;
        try {
          c.reset();
        } finally {
          resetting = false;
        }
      },
      builder: (state) => Semantics(
        container: true,
        label: widget.label,
        explicitChildNodes: true,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Focus(
              focusNode: trigger,
              canRequestFocus: !disabled,
              skipTraversal: true,
              onKeyEvent: (_, e) {
                if (trigger.hasPrimaryFocus &&
                    e is KeyDownEvent &&
                    (e.logicalKey == LogicalKeyboardKey.enter ||
                        e.logicalKey == LogicalKeyboardKey.space)) {
                  c.openPicker();
                  return KeyEventResult.handled;
                }
                return KeyEventResult.ignored;
              },
              child: SdkActionControl(
                button: true,
                label: widget.pickLabel,
                activate: disabled || picking ? null : c.openPicker,
                child: Text(widget.pickLabel),
              ),
            ),
            for (final (index, file) in c.value.indexed) item(index, file),
            Semantics(
              liveRegion: true,
              child: Text(state.errorText ?? error ?? c.message ?? ''),
            ),
          ],
        ),
      ),
    );
  }
}
