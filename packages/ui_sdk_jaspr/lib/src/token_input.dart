import 'input_event.dart' show isKeyEvent;
import 'press_keeps_focus.dart';
import 'client_render.dart';
import 'fieldset_state.dart';

import 'dart:async';

import 'package:universal_web/js_interop.dart';

import 'shortcuts.dart' show appleShortcuts, shortcutPress;
import 'primitive.dart' show SdkObservationScope;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/web.dart' as web;

class SdkTokenInput extends StatefulComponent {
  const SdkTokenInput({
    super.key,
    required this.id,
    required this.label,
    required this.controller,
    this.observe = true,
    this.placeholder,
    this.name,
    this.form,
    this.required = false,
    this.onSubmit,
    this.submitShortcut = 'mod+enter',
    this.attributes = const {},
    this.readOnly = false,
    this.disabled = false,
    this.tokenBuilder,
    this.removeIcon,
    this.getTokenDescription = describeInputToken,
  });
  final String id, label;
  final Map<String, String> attributes;
  final String? name, form, placeholder;
  final bool required;
  final void Function()? onSubmit;
  final String submitShortcut;

  /// Registers the field for agent observation. A typed primitive that hosts
  /// the field observes it instead.
  final bool observe;
  final TokenInputController controller;
  final bool readOnly, disabled;
  final Component Function(InputToken)? tokenBuilder;
  final Component? removeIcon;
  final String Function(InputToken) getTokenDescription;
  @override
  State<SdkTokenInput> createState() => _TokenEditor();
}

class _TokenEditor extends State<SdkTokenInput>
    with FieldsetState<SdkTokenInput> {
  @override
  web.HTMLElement? get fieldsetControl => editor as web.HTMLElement?;
  bool get disabled => component.disabled || fieldsetDisabled;
  final observation = ValueObservationBinding<List<Object?>>();
  TokenInputController get c => component.controller;
  web.Element? get editor => web.document.getElementById(component.id);
  bool get editable => !component.readOnly && !disabled;
  web.HTMLTextAreaElement? get formInput =>
      web.document.getElementById('${component.id}-form-input')
          as web.HTMLTextAreaElement?;
  late final reset = ((web.Event event) {
    if (event.target != formInput?.form) return;
    scheduleMicrotask(() {
      if (mounted && !event.defaultPrevented) c.reset();
    });
  }).toJS;

  late void Function() releaseLocked;
  // A menu on the same controller doesn't write into a locked editor.
  void bindLocked() => releaseLocked = c.bindLocked(() => !editable);

  late TokenAnnouncements announcements;
  String announcement = '';

  void update() {
    announcement =
        announcements.update(c.value, component.getTokenDescription) ??
        announcement;
    if (kIsWeb) {
      formInput?.value = c.text;
      if (c.value.isNotEmpty) editor?.removeAttribute('aria-invalid');
    }
    setState(() {});
    if (kIsWeb) context.binding.addPostFrameCallback(restore);
  }

  @override
  void initState() {
    super.initState();
    announcements = TokenAnnouncements(c.value);
    bindLocked();
    if (rendersOnClient(context)) c.addListener(update);
    if (kIsWeb) web.document.addEventListener('reset', reset, true.toJS);
  }

  @override
  void didUpdateComponent(SdkTokenInput old) {
    super.didUpdateComponent(old);
    if (old.controller != c) {
      old.controller.removeListener(update);
      releaseLocked();
      bindLocked();
      announcements = TokenAnnouncements(c.value);
      announcement = '';
      if (rendersOnClient(context)) c.addListener(update);
    }
  }

  @override
  void dispose() {
    if (kIsWeb) web.document.removeEventListener('reset', reset, true.toJS);
    observation.dispose();
    releaseLocked();
    c.removeListener(update);
    super.dispose();
  }

  int spanLength(web.Node node) {
    if (node.nodeType == 3) return node.textContent?.length ?? 0;
    if (node.nodeType == 1 &&
        (node as web.Element).hasAttribute('data-token-id')) {
      return 1;
    }
    int length = 0;
    for (
      var child = node.firstChild;
      child != null;
      child = child.nextSibling
    ) {
      length += spanLength(child);
    }
    return length;
  }

  int offset(web.Node node, int index) {
    final range = web.document.createRange()
      ..selectNodeContents(editor!)
      ..setEnd(node, index);
    return spanLength(range.cloneContents());
  }

  void readSelection() {
    final s = web.window.getSelection();
    if (s == null || s.rangeCount == 0) return;
    final r = s.getRangeAt(0), el = editor;
    if (el == null ||
        !el.contains(r.startContainer) ||
        !el.contains(r.endContainer)) {
      return;
    }
    c.select(
      offset(r.startContainer, r.startOffset),
      offset(r.endContainer, r.endOffset),
    );
  }

  void restore() {
    if (!mounted) return;
    final el = editor;
    if (composing || el == null || web.document.activeElement != el) return;
    (web.Node, int) point(int at) {
      for (var i = 0; i < el.childNodes.length; i++) {
        final node = el.childNodes.item(i)!, size = spanLength(node);
        if (at == 0) return (el, i);
        if (at < size && node.firstChild != null) return (node.firstChild!, at);
        at -= size;
      }
      return (el, el.childNodes.length);
    }

    final (a, i) = point(c.start);
    final (b, j) = point(c.end);
    final r = web.document.createRange()
      ..setStart(a, i)
      ..setEnd(b, j);
    web.window.getSelection()
      ?..removeAllRanges()
      ..addRange(r);
  }

  int revision = 0;
  bool composing = false;
  void reconcile() {
    final el = editor;
    if (!editable || composing || el == null) return;
    final parts = <TokenInputSegment>[];
    final tokens = {for (final t in c.value.whereType<InputToken>()) t.id: t};
    void visit(web.Node node) {
      if (node.nodeType == 3) {
        parts.add(TokenText(node.textContent ?? ''));
        return;
      }
      if (node.nodeType == 1) {
        final element = node as web.Element;
        final token = tokens[element.getAttribute('data-token-id')];
        if (token != null) {
          parts.add(token);
          return;
        }
        if (element.tagName == 'BR') {
          parts.add(const TokenText('\n'));
          return;
        }
      }
      for (
        var child = node.firstChild;
        child != null;
        child = child.nextSibling
      ) {
        visit(child);
      }
    }

    visit(el);
    final selection = web.window.getSelection();
    int? start, end;
    if (selection != null && selection.rangeCount > 0) {
      final range = selection.getRangeAt(0);
      if (el.contains(range.startContainer) &&
          el.contains(range.endContainer)) {
        start = offset(range.startContainer, range.startOffset);
        end = offset(range.endContainer, range.endOffset);
      }
    }
    final focused = web.document.activeElement == el;
    // Native composition and spellcheck may replace nodes owned by the renderer.
    setState(() => revision++);
    if (c.replace(0, c.length, parts, reason: TokenChangeReason.input) &&
        start != null &&
        end != null) {
      c.select(start, end);
    }
    if (focused) {
      context.binding.addPostFrameCallback(() {
        if (!mounted) return;
        (editor as web.HTMLElement?)?.focus();
        restore();
      });
    }
  }

  void before(web.Event event) {
    final e = event as web.InputEvent;
    if (!editable || e.isComposing || !e.cancelable) return;
    readSelection();
    switch (e.inputType) {
      case 'insertText':
      case 'insertReplacementText':
        e.preventDefault();
        c.insert([TokenText(e.data ?? '')], reason: TokenChangeReason.input);
      case 'insertParagraph':
      case 'insertLineBreak':
        e.preventDefault();
        c.insert([const TokenText('\n')], reason: TokenChangeReason.input);
      case 'deleteContentBackward':
      case 'deleteContentForward':
        e.preventDefault();
        c.delete(backward: e.inputType.endsWith('Backward'));
      case 'deleteWordBackward':
      case 'deleteWordForward':
      case 'deleteHardLineBackward':
      case 'deleteHardLineForward':
      case 'deleteSoftLineBackward':
      case 'deleteSoftLineForward':
        e.preventDefault();
        c.delete(
          backward: e.inputType.endsWith('Backward'),
          unit: e.inputType.startsWith('deleteWord')
              ? TokenDeletionUnit.word
              : TokenDeletionUnit.line,
        );
      case 'historyUndo':
      case 'historyRedo':
        e.preventDefault();
        c.history(redo: e.inputType == 'historyRedo');
    }
  }

  void clipboard(web.Event event) {
    final e = event as web.ClipboardEvent, data = e.clipboardData;
    if (data == null || disabled) return;
    readSelection();
    if (e.type == 'paste') {
      if (editable) {
        e.preventDefault();
        c.pasteClipboard(
          data.getData('text/plain'),
          html: data.getData('text/html'),
        );
      }
    } else if (c.start != c.end) {
      e.preventDefault();
      final transfer = c.clipboard();
      data.setData('text/plain', transfer.plain);
      data.setData('text/html', transfer.html);
      if (e.type == 'cut' && editable) {
        c.insert([], reason: TokenChangeReason.cut);
      }
    }
  }

  @override
  Component build(BuildContext context) {
    c.bindObservation(
      observation,
      component.observe
          ? SdkObservationScope.of(
              context,
              placement: observation,
              attributes: component.attributes,
            )
          : null,
      label: component.label,
      locked: () => disabled || component.readOnly,
    );
    final selected = c.selectedTokenIds;
    final placeholder = component.placeholder;
    return div(
      attributes: {
        'data-slot': 'token-input-root',
        'style': 'position:relative',
      },
      [
        div(
          id: component.id,
          key: ValueKey(revision),
          attributes: {
            'role': 'textbox',
            'aria-multiline': 'true',
            'aria-label': component.label,
            if (placeholder != null) 'aria-placeholder': placeholder,
            'contenteditable': editable.toString(),
            if (component.required) 'aria-required': 'true',
            'aria-readonly': component.readOnly.toString(),
            'aria-disabled': disabled.toString(),
            'tabindex': disabled ? '-1' : '0',
            'style': 'white-space:pre-wrap',
            'data-slot': 'token-input-editor',
            ...component.attributes,
          },
          events: {
            'focus': (_) => restore(),
            'beforeinput': before,
            'input': (_) {
              if (!composing) reconcile();
            },
            'compositionstart': (_) => composing = true,
            'compositionend': (_) {
              composing = false;
              reconcile();
            },
            'keydown': (event) {
              // A keydown with no key, like the one autofill sends, isn't a key.
              if (!isKeyEvent(event)) return;
              final e = event as web.KeyboardEvent;
              if (editable &&
                  !composing &&
                  !e.isComposing &&
                  !e.repeat &&
                  component.onSubmit != null &&
                  // An open suggestion menu on this editor takes the key.
                  !c.submitHeld &&
                  matchesShortcut(
                    shortcutPress(e),
                    component.submitShortcut,
                    apple: appleShortcuts,
                  )) {
                e.preventDefault();
                if (!component.required || c.value.isNotEmpty) {
                  component.onSubmit!();
                }
                return;
              }
              if (editable &&
                  !composing &&
                  (e.metaKey || e.ctrlKey) &&
                  !e.altKey &&
                  ['z', 'y'].contains(e.key.toLowerCase())) {
                e.preventDefault();
                c.history(redo: e.shiftKey || e.key.toLowerCase() == 'y');
              }
            },
            'paste': clipboard,
            'copy': clipboard,
            'cut': clipboard,
            'keyup': (_) => readSelection(),
            'pointerup': (_) => readSelection(),
          },
          [
            for (final part in c.value)
              if (part is InputToken)
                token(part, selected.contains(part.id))
              else
                span([.text(part.label)]),
          ],
        ),
        if (placeholder != null && c.value.isEmpty)
          span(
            attributes: {
              'aria-hidden': 'true',
              'data-slot': 'token-input-placeholder',
              'style': 'position:absolute;inset-block-start:0;inset-inline-start:0;pointer-events:none',
            },
            [.text(placeholder)],
          ),
        textarea(
          id: '${component.id}-form-input',
          name: component.name,
          disabled: disabled,
          attributes: {
            'data-slot': 'token-input-form-input',
            'aria-hidden': 'true',
            'tabindex': '-1',
            'style': visuallyHidden,
            if (component.form case final id?) 'form': id,
            if (component.required) 'required': '',
            if (component.readOnly) 'readonly': '',
          },
          events: {
            'invalid': (e) {
              // Put the error on the editor the user can correct.
              e.preventDefault();
              editor?.setAttribute('aria-invalid', 'true');
              (editor as web.HTMLElement?)?.focus();
            },
          },
          [.text(!kIsWeb && c.text.startsWith('\n') ? '\n${c.text}' : c.text)],
        ),
        div(
          attributes: {
            'role': 'status',
            'aria-atomic': 'true',
            'style': visuallyHidden,
          },
          [.text(announcement)],
        ),
      ],
    );
  }

  static const visuallyHidden =
      'position:absolute;inset:0;margin:0;clip-path:inset(50%);width:1px;height:1px;overflow:hidden;pointer-events:none';

  Component token(InputToken token, bool selected) => span(
    key: ValueKey(token.id),
    attributes: {
      'data-token-id': token.id!,
      'data-token-type': token.type,
      if (token.status case final status?) 'data-status': status,
      if (token.status == 'pending') 'aria-busy': 'true',
      if (token.status == 'pending') 'data-pending': '',
      if (token.status == 'unresolved') 'data-unresolved': '',
      if (selected) 'data-selected': '',
      if (disabled) 'data-disabled': '',
      if (component.readOnly) 'data-readonly': '',
      'data-slot': 'token-input-token',
      'contenteditable': 'false',
      'aria-label': '${token.label}, ${component.getTokenDescription(token)}',
    },
    [
      component.tokenBuilder?.call(token) ?? Component.text(token.label),
      if (component.removeIcon case final icon?)
        button(
          type: ButtonType.button,
          disabled: !editable,
          attributes: {
            'tabindex': '-1',
            'aria-hidden': 'true',
            'data-slot': 'token-input-token-remove',
          },
          events: {
            // The caret stays in the editor around the button.
            ...pressKeepsFocus(),
            'click': (_) {
              if (!editable) return;
              readSelection();
              (editor as web.HTMLElement?)?.focus();
              c.removeToken(token.id!, pointer: true);
            },
          },
          [icon],
        ),
    ],
  );
}
