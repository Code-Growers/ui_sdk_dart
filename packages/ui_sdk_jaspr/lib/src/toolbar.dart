import 'fieldset_state.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/web.dart' as web;

class SdkToolbar extends StatefulComponent {
  const SdkToolbar({
    super.key,
    required this.id,
    required this.label,
    required this.controller,
    this.itemBuilder,
  });
  final String id, label;
  final ToolbarController controller;
  final Component Function(ToolbarItem)? itemBuilder;
  @override
  State<SdkToolbar> createState() => _ToolbarState();
}

class _ToolbarState extends State<SdkToolbar> with FieldsetState<SdkToolbar> {
  final root = GlobalNodeKey<web.HTMLElement>();
  @override
  web.HTMLElement? get fieldsetControl => root.currentNode;
  ToolbarController get c => component.controller;
  int request = 0;
  String id(String value) => '${component.id}-${Uri.encodeComponent(value)}';
  void refresh() {
    if (kIsWeb && request != c.focusRequest) {
      request = c.focusRequest;
      final target =
          web.document.getElementById(id(c.active!)) as web.HTMLElement?;
      target?.focus();
      if (target != null &&
          target.tagName == 'TEXTAREA' &&
          c.caretAtEnd != null) {
        final el = target as web.HTMLTextAreaElement,
            offset = c.caretAtEnd! ? el.value.length : 0;
        el.setSelectionRange(offset, offset);
      }
      if (target != null && target.tagName == 'INPUT' && c.caretAtEnd != null) {
        final el = target as web.HTMLInputElement,
            offset = c.caretAtEnd! ? el.value.length : 0;
        el.setSelectionRange(offset, offset);
      }
    }
    setState(() {});
  }

  @override
  void initState() {
    super.initState();
    request = c.focusRequest;
    c.addListener(refresh);
  }

  @override
  void didUpdateComponent(SdkToolbar old) {
    super.didUpdateComponent(old);
    if (old.controller != c) {
      old.controller.removeListener(refresh);
      request = c.focusRequest;
      c.addListener(refresh);
    }
  }

  @override
  void dispose() {
    c.removeListener(refresh);
    super.dispose();
  }

  String get orientation => c.vertical ? 'vertical' : 'horizontal';
  Component part(ToolbarPart part, bool inherited) {
    if (part is ToolbarSeparator)
      return div(
        attributes: {
          'role': 'separator',
          'aria-orientation': c.vertical ? 'horizontal' : 'vertical',
          'data-slot': 'toolbar-separator',
        },
        [],
      );
    if (part is ToolbarGroup)
      return div(
        attributes: {
          'role': 'group',
          'aria-label': part.label,
          'data-slot': 'toolbar-group',
          if (inherited || part.disabled) 'aria-disabled': 'true',
        },
        [
          for (final child in part.children)
            this.part(child, inherited || part.disabled),
        ],
      );
    final item = part as ToolbarItem,
        value = item.value,
        disabled = fieldsetDisabled || c.isDisabled(value);
    final attrs = {
      'tabindex': !fieldsetDisabled && c.active == value ? '0' : '-1',
      'data-slot': 'toolbar-${item.kind.name}',
      if (disabled) 'aria-disabled': 'true',
      'aria-label': item.label,
      if (item.pressed case final pressed?)
        'aria-pressed': pressed().toString(),
    };
    final events = <String, EventCallback>{
      'focus': (_) => c.didFocus(value),
      'keydown': (event) {
        final e = event as web.KeyboardEvent,
            el = e.currentTarget as web.HTMLElement;
        if (e.defaultPrevented || e.isComposing) return;
        ToolbarSelection? selection;
        if (item.kind == ToolbarKind.input) {
          if (item.multiline) {
            final input = el as web.HTMLTextAreaElement;
            selection = (
              start: input.selectionStart,
              end: input.selectionEnd,
              length: input.value.length,
            );
          } else {
            final input = el as web.HTMLInputElement;
            selection = (
              start: input.selectionStart ?? 0,
              end: input.selectionEnd ?? 0,
              length: input.value.length,
            );
          }
        }
        if (c.key(
          value,
          e.key,
          rtl: web.window.getComputedStyle(el).direction == 'rtl',
          modified: e.shiftKey || e.altKey || e.ctrlKey || e.metaKey,
          selection: selection,
        )) {
          e.preventDefault();
          e.stopPropagation();
        }
      },
      if (item.kind != ToolbarKind.input)
        'click': (event) {
          if (disabled || !c.activate(value)) event.preventDefault();
        },
    };
    if (item.multiline)
      return textarea(
        key: ValueKey(value),
        id: id(value),
        disabled: fieldsetDisabled || !c.focusable(value),
        attributes: {...attrs, if (disabled) 'readonly': ''},
        events: {
          ...events,
          'input': (e) => c.input(
            value,
            (e.currentTarget as web.HTMLTextAreaElement).value,
          ),
        },
        [.text(c.text(value))],
      );
    if (item.kind == ToolbarKind.input)
      return input(
        key: ValueKey(value),
        id: id(value),
        type: InputType.text,
        value: c.text(value),
        disabled: fieldsetDisabled || !c.focusable(value),
        attributes: {...attrs, if (disabled) 'readonly': ''},
        events: {
          ...events,
          'input': (e) =>
              c.input(value, (e.currentTarget as web.HTMLInputElement).value),
        },
      );
    final content =
        component.itemBuilder?.call(item) ?? Component.text(item.label);
    if (item.kind == ToolbarKind.link)
      return Component.element(
        key: ValueKey(value),
        tag: 'a',
        id: id(value),
        attributes: {
          ...attrs,
          'role': 'link',
          if (!disabled) 'href': item.href!,
        },
        events: events,
        children: [content],
      );
    return button(
      key: ValueKey(value),
      id: id(value),
      type: ButtonType.button,
      disabled: fieldsetDisabled || !c.focusable(value),
      attributes: attrs,
      events: events,
      [content],
    );
  }

  @override
  Component build(BuildContext context) => div(
    key: root,
    id: component.id,
    attributes: {
      'role': 'toolbar',
      'aria-label': component.label,
      'aria-orientation': orientation,
      'data-slot': 'toolbar-root',
      if (fieldsetDisabled || c.disabled) 'aria-disabled': 'true',
    },
    [for (final p in c.parts) part(p, c.disabled)],
  );
}
