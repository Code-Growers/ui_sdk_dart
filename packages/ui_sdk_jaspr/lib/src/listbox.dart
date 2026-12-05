import 'option_groups.dart';
import 'observation_names.dart' show visibleObservationChoice;
import 'list_option_reveal.dart';
import 'scroll_picker.dart' show pagedElsewhere;
import 'dom_tree.dart' show elementInTree, typeaheadLabel;
import 'dart:async';
import 'package:universal_web/js_interop.dart';
import 'primitive.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/web.dart' as web;
import 'controller_view.dart';

class SdkListbox extends StatefulComponent {
  const SdkListbox({
    super.key,
    required this.id,
    required this.label,
    required this.controller,
    this.horizontal = false,
    this.name,
    this.form,
    this.virtualFocus = false,
    this.keepInView = true,
    this.itemBuilder,
  });
  final String id, label;
  final String? name, form;
  final bool virtualFocus, keepInView;
  final ListboxController controller;
  final bool horizontal;
  final Component Function(SelectOption option, bool selected, bool active)?
  itemBuilder;
  @override
  State<SdkListbox> createState() => _ListboxState();
}

class _ListboxState extends State<SdkListbox> {
  final observation = ValueObservationBinding<List<String>>();
  final list = GlobalNodeKey<web.HTMLElement>();
  final proxy = GlobalNodeKey<web.HTMLInputElement>();
  late final reset = ((web.Event e) {
    if (e.target == proxy.currentNode?.form)
      scheduleMicrotask(() {
        if (!mounted) return;
        if (!e.defaultPrevented) component.controller.reset();
        proxy.currentNode?.checked = component.controller.value.isNotEmpty;
      });
  }).toJS;
  @override
  void initState() {
    super.initState();
    if (kIsWeb) web.document.addEventListener('reset', reset, true.toJS);
  }

  @override
  void dispose() {
    observation.dispose();
    if (kIsWeb) web.document.removeEventListener('reset', reset, true.toJS);
    super.dispose();
  }

  bool initialRowShown = false;
  void revealInitialRow() {
    final root = list.currentNode, c = component.controller;
    if (initialRowShown || root == null || c.options.isEmpty) return;
    final value = c.value.firstOrNull;
    if (component.keepInView && value != null) {
      final row = elementInTree(root, optionId(value)) as web.HTMLElement?;
      if (row == null) return;
      revealListOption(row, root, horizontal: component.horizontal);
    }
    initialRowShown = true;
  }

  @override
  void didUpdateComponent(SdkListbox old) {
    super.didUpdateComponent(old);
    if (old.controller != component.controller) initialRowShown = false;
  }

  final clock = Stopwatch()..start();
  String optionId(String value) =>
      '${component.id}-${Uri.encodeComponent(value)}';

  Iterable<AgentItem>? renderedItems() {
    final root = kIsWeb ? list.currentNode : null;
    if (root == null) return null;
    final byId = {
      for (final option in component.controller.options)
        optionId(option.value): option,
    };
    final items = <AgentItem>[];
    final nodes = root.querySelectorAll('[role=option]');
    for (var i = 0; i < nodes.length; i++) {
      final node = nodes.item(i) as web.HTMLElement;
      if (node.closest('[role=listbox]') != root ||
          !visibleObservationChoice(node))
        continue;
      final option = byId.remove(node.id);
      if (option != null) items.add(option.agentItem);
    }
    return items;
  }

  @override
  Component build(BuildContext context) {
    final c = component.controller;
    observation.bind(
      SdkObservationScope.of(context, placement: observation),
      c,
      items: () => c.options.map((option) => option.agentItem),
      renderedItems: renderedItems,
      component: 'listbox',
      extraActions: c.observationActions,
      key: 'value',
      action: 'setValue',
      read: () => c.value,
      write: c.setValue,
      locked: () =>
          c.disabled ||
          c.readOnly ||
          kIsWeb && proxy.currentNode?.matches(':disabled') == true,
      label: component.label,
    );
    return ControllerView(
      controller: c,
      builder: () {
        if (kIsWeb)
          context.binding.addPostFrameCallback(() {
            if (!mounted) return;
            proxy.currentNode?.checked = c.value.isNotEmpty;
            revealInitialRow();
          });
        return div([
          div(
            key: list,
            id: component.id,
            attributes: {
              'role': 'listbox',
              'aria-label': component.label,
              'tabindex':
                  c.disabled || !component.virtualFocus && c.active != null
                  ? '-1'
                  : '0',
              'aria-orientation': component.horizontal
                  ? 'horizontal'
                  : 'vertical',
              if (c.multiple) 'aria-multiselectable': 'true',
              if (c.disabled) 'aria-disabled': 'true',
              if (c.readOnly) 'aria-readonly': 'true',
              if (c.active case final active? when component.virtualFocus)
                'aria-activedescendant': optionId(active),
            },
            events: {
              'keydown': (e) {
                final k = e as web.KeyboardEvent;
                if (proxy.currentNode?.matches(':disabled') == true ||
                    k.isComposing ||
                    k.altKey ||
                    k.defaultPrevented)
                  return;
                final node = k.currentTarget as web.HTMLElement;
                final target = k.target;
                if (target != null &&
                    target.isA<web.Element>() &&
                    (target as web.Element).closest('[role=listbox]') != node)
                  return;
                // A scroll picker pages by what fits in view.
                if ((k.key == 'PageDown' || k.key == 'PageUp') &&
                    pagedElsewhere(node))
                  return;
                if (c.handleKey(
                  k.key,
                  shift: k.shiftKey,
                  modifier: k.ctrlKey || k.metaKey,
                  horizontal: component.horizontal,
                  rtl: web.window.getComputedStyle(node).direction == 'rtl',
                  elapsed: clock.elapsed,
                  labelForSearch: component.itemBuilder == null
                      ? null
                      : (option) => typeaheadLabel(
                          elementInTree(node, optionId(option.value)),
                          option.label,
                        ),
                )) {
                  k.preventDefault();
                  k.stopPropagation();
                  if (c.active case final active?) {
                    final item = elementInTree(
                      node,
                      optionId(active),
                    ) as web.HTMLElement?;
                    if (item != null) {
                      if (!component.virtualFocus)
                        item.focus(web.FocusOptions(preventScroll: true));
                      if (component.keepInView)
                        revealListOption(
                          item,
                          node,
                          horizontal: component.horizontal,
                        );
                    }
                  }
                }
              },
            },
            renderOptionGroups(
              component.id,
              c.options,
              (o) => div(
                id: optionId(o.value),
                attributes: {
                  'role': 'option',
                  if (!component.virtualFocus)
                    'tabindex': !c.disabled && c.active == o.value ? '0' : '-1',
                  'aria-selected': '${c.value.contains(o.value)}',
                  if (o.disabled) 'aria-disabled': 'true',
                  if (c.active == o.value) 'data-active': '',
                },
                events: {
                  'mousedown': (e) {
                    if ((e as web.MouseEvent).shiftKey) e.preventDefault();
                  },
                  'click': (e) {
                    if (c.disabled ||
                        o.disabled ||
                        proxy.currentNode?.matches(':disabled') == true)
                      return;
                    final k = e as web.MouseEvent;
                    (web.document.getElementById(
                              component.virtualFocus
                                  ? component.id
                                  : optionId(o.value),
                            )
                            as web.HTMLElement?)
                        ?.focus();
                    c.press(
                      o.value,
                      shift: k.shiftKey,
                      modifier: k.ctrlKey || k.metaKey,
                      touch:
                          k.detail == 0 ||
                          ((e as web.PointerEvent).pointerType == 'touch'),
                    );
                  },
                },
                [
                  component.itemBuilder?.call(
                        o,
                        c.value.contains(o.value),
                        c.active == o.value,
                      ) ??
                      Component.text(o.label),
                ],
              ),
            ),
          ),
          input(
            key: proxy,
            type: InputType.checkbox,
            checked: c.value.isNotEmpty,
            disabled: c.disabled,
            attributes: {
              'tabindex': '-1',
              'aria-hidden': 'true',
              if (c.required && !c.readOnly) 'required': '',
              'style':
                  'position:absolute;width:1px;height:1px;clip-path:inset(50%);pointer-events:none',
              if (component.form case final form?) 'form': form,
            },
            events: {
              'invalid': (e) {
                e.preventDefault();
                (web.document.getElementById(
                          !component.virtualFocus && c.active != null
                              ? optionId(c.active!)
                              : component.id,
                        )
                        as web.HTMLElement?)
                    ?.focus();
              },
            },
          ),
          if (component.name != null)
            for (final value in c.value)
              input(
                type: InputType.hidden,
                name: component.name,
                attributes: {if (component.form case final form?) 'form': form},
                value: value,
                disabled: c.disabled,
              ),
        ]);
      },
    );
  }
}
