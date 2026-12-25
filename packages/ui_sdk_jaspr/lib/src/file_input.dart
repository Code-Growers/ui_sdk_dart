// Jaspr's HTML elements are lowercase classes (label, form, option, a, b,
// i, p, s...), so short parameter names here shadow them on purpose.
// ignore_for_file: avoid_types_as_parameter_names
import 'input_event.dart' show isKeyEvent;
import 'client_render.dart';
import 'primitive.dart' show SdkObservationScope;

import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;

typedef BrowserFileInputController = FileInputController<web.File>;

SdkFile<web.File> _wrap(web.File f, [String? path]) => SdkFile(
  handle: f,
  name: f.name,
  type: f.type,
  size: f.size,
  relativePath:
      path ?? (f.webkitRelativePath.isEmpty ? f.name : f.webkitRelativePath),
);
List<SdkFile<web.File>> _files(web.FileList? list) => [
  if (list != null)
    for (var i = 0; i < list.length; i++) _wrap(list.item(i)!),
];

const _systemFiles = {'.DS_Store', 'Thumbs.db', 'desktop.ini'};

/// The most files read from dropped folders, so a huge folder can't stall the page.
const folderFileLimit = 1000;

/// The most entries visited in one drop, counting folders and skipped files.
const _folderEntryLimit = 10000;

/// Reads files from dropped [entries], walking into folders, up to [limit]
/// files and 10,000 entries, folders included. A folder's reader returns its
/// entries in batches (100 at a time in Chromium), so it's read until it
/// returns none. Each file keeps its path inside the folder as its relative
/// path. System files like `.DS_Store` are skipped. An entry that fails to read
/// keeps the files read before it, and the rest still read; [onError] hears the
/// failure.
Future<List<SdkFile<web.File>>> readDroppedEntries(
  Iterable<web.FileSystemEntry> entries, {
  int limit = folderFileLimit,
  void Function(Object error)? onError,
}) async {
  final files = <SdkFile<web.File>>[];
  var visited = 0;
  bool full() => files.length >= limit || visited >= _folderEntryLimit;
  Future<void> visit(web.FileSystemEntry entry) async {
    if (full()) return;
    visited++;
    final path = entry.fullPath.replaceFirst(RegExp('^/'), '');
    if (entry.isFile) {
      if (_systemFiles.contains(path.split('/').last)) return;
      final result = Completer<web.File>();
      (entry as web.FileSystemFileEntry).file(
        ((web.File file) => result.complete(file)).toJS,
        ((JSAny? e) => result.completeError(
          StateError(
            e != null && e.isA<web.DOMException>()
                ? (e as web.DOMException).message
                : 'Could not read $path',
          ),
        )).toJS,
      );
      files.add(_wrap(await result.future, path));
      return;
    }
    if (!entry.isDirectory) return;
    final reader = (entry as web.FileSystemDirectoryEntry).createReader();
    while (true) {
      final result = Completer<List<web.FileSystemEntry>>();
      reader.readEntries(
        ((JSArray<web.FileSystemEntry> list) => result.complete(
          list.toDart.toList(),
        )).toJS,
        ((JSAny? e) => result.completeError(
          StateError(
            e != null && e.isA<web.DOMException>()
                ? (e as web.DOMException).message
                : 'Could not read $path',
          ),
        )).toJS,
      );
      final batch = await result.future;
      if (batch.isEmpty || full()) return;
      for (final child in batch) {
        await visit(child);
      }
    }
  }

  for (final entry in entries) {
    try {
      await visit(entry);
    } catch (error) {
      onError?.call(error);
    }
  }
  return files;
}

class SdkFileInput extends StatefulComponent {
  const SdkFileInput({
    super.key,
    required this.controller,
    this.observe = true,
    required this.id,
    required this.label,
    this.name,
    this.form,
    this.capture,
    this.documentDrop = false,
    this.dropTarget,
    this.pasteTarget,
    this.pickLabel = 'Choose files',
    this.removeLabel = 'Remove',
    this.onReadError,
  });

  /// Registers the field for agent observation. A typed primitive that hosts
  /// the field observes it instead.
  final bool observe;
  final FileInputController<web.File> controller;
  final String id, label, pickLabel, removeLabel;
  final String? name, form, capture;
  final bool documentDrop;

  /// An additional drop zone selected from the document.
  final String? dropTarget;

  /// A selector for an additional paste target, or "document" for the whole page.
  final String? pasteTarget;
  final void Function(Object error)? onReadError;
  @override
  State<SdkFileInput> createState() => _FileState();
}

class _FileState extends State<SdkFileInput> {
  FileInputController<web.File> get c => component.controller;
  web.HTMLInputElement? get el =>
      web.document.getElementById(component.id) as web.HTMLInputElement?;
  final observation = ValueObservationBinding<List<String>>();
  int request = 0, dragDepth = 0;
  bool dragAccept = false;
  Future<void> queued = Future.value();
  void writeFiles() {
    final input = el;
    if (input == null) return;
    if (component.name == null && !c.required) {
      input.value = '';
      return;
    }
    final current = input.files;
    if (current != null &&
        current.length == c.value.length &&
        c.value.indexed.every((p) => current.item(p.$1) == p.$2.handle)) {
      return;
    }
    final transfer = web.DataTransfer();
    for (final file in c.value) {
      transfer.items.add(file.handle);
    }
    input.files = transfer.files;
  }

  void update() {
    if (kIsWeb) {
      writeFiles();
      if (request != c.pickerRequest) {
        request = c.pickerRequest;
        el?.click();
      }
    }
    setState(() {});
  }

  bool get disabled =>
      c.disabled || (kIsWeb && el?.matches(':disabled') == true);

  bool matchesExternalTarget(web.Event event, String? selector) {
    if (selector == null) return false;
    if (selector == 'document') return true;
    final target = event.target;
    return target != null &&
        target.isA<web.Element>() &&
        (target as web.Element).closest(selector) != null;
  }

  bool acceptsExternalDrop(web.Event event) =>
      !event.defaultPrevented &&
      !nativeFileTarget(event) &&
      (component.documentDrop ||
          matchesExternalTarget(event, component.dropTarget));

  bool nativeFileTarget(web.Event event) {
    final target = event.target;
    return target != null &&
        target.isA<web.Element>() &&
        (target as web.Element).matches('input[type=file]');
  }

  static const _editablePasteTarget =
      'textarea:not([readonly]), input:not([readonly]):is('
      ':not([type]), [type=text], [type=search], [type=email], '
      '[type=url], [type=tel], [type=password], [type=number]), '
      '[contenteditable]:not([contenteditable=false])';
  static final _imageUrl = RegExp(r'^[a-z][\w+.-]*:\S+$', caseSensitive: false);
  static const _htmlWrappers =
      r'(?:\s|<!--(?:[^-]|-(?!->))*-->|</?(?:html|head|body|meta)\b[^>]*>)*';
  static final _loneImage = RegExp(
    '^$_htmlWrappers'
    r'<img\b[^>]*>'
    '$_htmlWrappers'
    r'$',
    caseSensitive: false,
  );

  bool pastesText(web.ClipboardEvent event, web.DataTransfer data) {
    final target = event.target;
    if (target == null ||
        !target.isA<web.Element>() ||
        (target as web.Element).closest(_editablePasteTarget) == null) {
      return false;
    }
    final text = data.getData('text/plain').trim();
    final html = data.getData('text/html').trim();
    return text.isNotEmpty &&
        html.isNotEmpty &&
        (!_imageUrl.hasMatch(text) || !_loneImage.hasMatch(html));
  }

  void paste(web.ClipboardEvent e) {
    if (e.defaultPrevented || disabled) return;
    final data = e.clipboardData;
    if (data == null || pastesText(e, data)) return;
    final files = _files(data.files);
    if (files.isEmpty) {
      for (var i = 0; i < data.items.length; i++) {
        if (data.items[i].getAsFile() case final file?) files.add(_wrap(file));
      }
    }
    if (files.isEmpty) return;
    e.preventDefault();
    c.receive(files, reason: FileInputReason.paste);
  }

  late final pagePaste = ((web.ClipboardEvent event) {
    if (matchesExternalTarget(event, component.pasteTarget)) paste(event);
  }).toJS;
  late final pageOver = ((web.DragEvent event) {
    if (!acceptsExternalDrop(event)) return;
    if (event.dataTransfer case final data? when fileDrag(data)) {
      event.preventDefault();
      data.dropEffect = disabled ? 'none' : 'copy';
    }
  }).toJS;
  late final pageDrop = ((web.DragEvent event) {
    if (acceptsExternalDrop(event)) drop(event);
  }).toJS;
  late final reset = ((web.Event e) {
    if (e.target == el?.form) {
      scheduleMicrotask(() {
        if (mounted && !e.defaultPrevented) {
          c.reset();
          writeFiles();
        }
      });
    }
  }).toJS;
  @override
  void initState() {
    super.initState();
    request = c.pickerRequest;
    if (rendersOnClient(context)) c.addListener(update);
    if (kIsWeb) {
      web.document.addEventListener('reset', reset, true.toJS);
      web.document.addEventListener('paste', pagePaste);
      web.window.addEventListener('dragover', pageOver);
      web.window.addEventListener('drop', pageDrop);
      context.binding.addPostFrameCallback(() {
        if (mounted) writeFiles();
      });
    }
  }

  @override
  void didUpdateComponent(SdkFileInput old) {
    super.didUpdateComponent(old);
    if (old.controller != c) {
      old.controller.removeListener(update);
      request = c.pickerRequest;
      if (rendersOnClient(context)) c.addListener(update);
    }
    if (kIsWeb) {
      context.binding.addPostFrameCallback(() {
        if (mounted) writeFiles();
      });
    }
  }

  @override
  void dispose() {
    observation.dispose();
    c.removeListener(update);
    if (kIsWeb) {
      web.document.removeEventListener('reset', reset, true.toJS);
      web.document.removeEventListener('paste', pagePaste);
      web.window.removeEventListener('dragover', pageOver);
      web.window.removeEventListener('drop', pageDrop);
    }
    super.dispose();
  }

  bool fileDrag(web.DataTransfer d) =>
      d.types.toDart.any((type) => type.toDart == 'Files');
  void drop(web.DragEvent e) {
    final d = e.dataTransfer;
    if (e.defaultPrevented || d == null || !fileDrag(d)) return;
    e.preventDefault();
    setState(() => dragDepth = 0);
    if (disabled) return;
    final owner = c, raw = _files(d.files);
    final entries = [
      if (c.directory)
        for (var i = 0; i < d.items.length; i++)
          if (d.items[i].webkitGetAsEntry() case final entry?) entry,
    ];
    if (entries.isEmpty) {
      owner.receive(raw, reason: FileInputReason.drop);
      return;
    }
    queued = queued.then((_) async {
      final files = await readDroppedEntries(
        entries,
        onError: (error) {
          if (mounted) component.onReadError?.call(error);
        },
      );
      if (mounted && owner == c && !disabled) {
        c.receive(files, reason: FileInputReason.drop);
      }
    });
  }

  void focus(int i) {
    (web.document.getElementById(
      i < 0 ? '${component.id}-trigger' : '${component.id}-item-$i',
    ) as web.HTMLElement?)?.focus();
  }

  void remove(int index) {
    final file = c.value[index];
    if (c.remove(file)) {
      context.binding.addPostFrameCallback(() {
        if (mounted && !c.value.contains(file)) {
          focus(c.value.isEmpty ? -1 : index.clamp(0, c.value.length - 1));
        }
      });
    }
  }

  Component item(int i, SdkFile<web.File> file) {
    return li(
      id: '${component.id}-item-$i',
      attributes: {
        'tabindex': c.activeIndex == i ? '0' : '-1',
        'data-slot': 'file-input-item',
      },
      events: {
        'focus': (_) => c.focusItem(i),
        'keydown': (event) {
          // A keydown with no key, like the one autofill sends, isn't a key.
          if (!isKeyEvent(event)) return;
          final e = event as web.KeyboardEvent;
          if (e.target != e.currentTarget ||
              e.metaKey ||
              e.ctrlKey ||
              e.altKey) {
            return;
          }
          if (e.key == 'Delete' || e.key == 'Backspace') {
            e.preventDefault();
            remove(i);
            return;
          }
          final rtl =
              web.window
                  .getComputedStyle(e.currentTarget as web.Element)
                  .direction ==
              'rtl';
          final next = switch (e.key) {
            'Home' => 0,
            'End' => c.value.length - 1,
            'ArrowUp' => i - 1,
            'ArrowDown' => i + 1,
            'ArrowLeft' => i + (rtl ? 1 : -1),
            'ArrowRight' => i + (rtl ? -1 : 1),
            _ => null,
          };
          if (next != null) {
            e.preventDefault();
            focus(next.clamp(0, c.value.length - 1));
          }
        },
      },
      [
        .text('${file.relativePath} (${formatFileSize(file.size)})'),
        button(
          type: ButtonType.button,
          disabled: c.disabled,
          attributes: {'aria-label': '${component.removeLabel} ${file.name}'},
          onClick: () => remove(i),
          [.text(component.removeLabel)],
        ),
      ],
    );
  }

  @override
  Component build(BuildContext context) {
    c.bindObservation(
      observation,
      component.observe
          ? SdkObservationScope.of(context, placement: observation)
          : null,
      label: component.label,
      locked: () => disabled,
    );
    final w = component;
    return div(
      attributes: {
        'role': 'group',
        'aria-label': w.label,
        'data-slot': 'file-input-root',
      },
      [
        input(
          id: w.id,
          type: InputType.file,
          name: w.name,
          disabled: c.disabled,
          attributes: {
            'aria-label': w.label,
            'tabindex': '-1',
            'style': 'position:absolute;inset:0;width:1px;height:1px;margin:0;overflow:hidden;clip-path:inset(50%)',
            if (c.multiple) 'multiple': '',
            if (c.directory) 'webkitdirectory': '',
            if (c.required) 'required': '',
            if (w.form != null) 'form': w.form!,
            if (w.capture != null) 'capture': w.capture!,
            if (c.accept.isNotEmpty) 'accept': c.accept.join(','),
          },
          events: {
            'change': (_) {
              c.receive(_files(el?.files));
              writeFiles();
            },
          },
        ),
        div(
          attributes: {
            'data-slot': 'file-input-dropzone',
            if (dragDepth > 0)
              (dragAccept ? 'data-drag-accept' : 'data-drag-reject'): '',
          },
          events: {
            'dragenter': (event) {
              final e = event as web.DragEvent, d = e.dataTransfer;
              if (d == null || !fileDrag(d) || c.disabled) return;
              e.preventDefault();
              setState(() {
                dragDepth++;
                dragAccept = c.acceptsDrag([
                  for (int i = 0; i < d.items.length; i++)
                    if (d.items[i].kind == 'file') d.items[i].type,
                ]);
              });
            },
            'dragover': (event) {
              final e = event as web.DragEvent;
              if (e.dataTransfer case final d? when fileDrag(d)) {
                e.preventDefault();
                d.dropEffect = disabled ? 'none' : 'copy';
              }
            },
            'dragleave': (_) {
              if (dragDepth > 0) setState(() => dragDepth--);
            },
            'drop': (e) => drop(e as web.DragEvent),
            'paste': (event) => paste(event as web.ClipboardEvent),
          },
          [
            button(
              id: '${w.id}-trigger',
              type: ButtonType.button,
              disabled: c.disabled,
              onClick: c.openPicker,
              [.text(w.pickLabel)],
            ),
          ],
        ),
        ul([for (final (i, file) in c.value.indexed) item(i, file)]),
        div(
          attributes: {'role': 'status', 'aria-live': 'polite'},
          [.text(c.message ?? '')],
        ),
      ],
    );
  }
}
