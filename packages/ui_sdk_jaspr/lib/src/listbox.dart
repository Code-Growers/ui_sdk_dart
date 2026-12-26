// Jaspr's HTML elements are lowercase classes (label, form, option, a, b,
// i, p, s...), so short parameter names here shadow them on purpose.
// ignore_for_file: avoid_types_as_parameter_names
import 'input_event.dart' show isKeyEvent;
import 'option_groups.dart';
import 'observation_names.dart'
    show
        agentChoiceConfirm,
        agentConfirm,
        observationOffLimits,
        observationSecret,
        visibleObservationChoice;
import 'hidden_options.dart';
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
    if (e.target == proxy.currentNode?.form) {
      scheduleMicrotask(() {
        if (!mounted) return;
        if (!e.defaultPrevented) component.controller.reset();
        proxy.currentNode?.checked = component.controller.value.isNotEmpty;
      });
    }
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

  /// With virtual focus, the highlight shows only while focus is in the list.
  bool focusInside = false;

  /// The highlight the page last showed. When code moves it while focus is
  /// on an option, focus follows it.
  String? shownActive;
  void followHighlight() {
    final root = list.currentNode, c = component.controller;
    final previous = shownActive;
    shownActive = c.active;
    if (component.virtualFocus || root == null || c.active == previous) return;
    final focused = web.document.activeElement;
    if (focused == null ||
        !root.contains(focused) ||
        focused.getAttribute('role') != 'option') {
      return;
    }
    final row = elementInTree(root, optionId(c.active!)) as web.HTMLElement?;
    if (row != null && row != focused) {
      row.focus(web.FocusOptions(preventScroll: true));
    }
  }

  String optionId(String value) =>
      '${component.id}-${Uri.encodeComponent(value)}';

  /// Whether the page keeps an option it renders from agents, by hiding it or
  /// by a mark.
  bool hides(String value) {
    final root = kIsWeb ? list.currentNode : null;
    final el = root == null ? null : elementInTree(root, optionId(value));
    return el != null &&
        (component.controller.hidesOption?.call(value) == true ||
            observationOffLimits(el) ||
            observationSecret(el));
  }

  /// What a selected option an agent doesn't see needs approved before a step
  /// takes it out.
  Iterable<String?> heldConfirms(AgentStep step) sync* {
    final root = kIsWeb ? list.currentNode : null, c = component.controller;
    if (root == null ||
        !const {'setValue', 'clear'}.contains(step.action) ||
        !c.value.any(hides)) {
      return;
    }
    final input = step.arguments.firstOrNull;
    final asked = input is List ? input : [input];
    for (final option in c.options) {
      if (!c.value.contains(option.value) ||
          asked.contains(option.value) ||
          !hides(option.value)) {
        continue;
      }
      yield option.agentItem.confirm;
      yield agentChoiceConfirm(
        elementInTree(root, optionId(option.value))!,
        agentConfirm(root),
      );
    }
  }

  Iterable<AgentItem>? renderedItems() {
    final root = kIsWeb ? list.currentNode : null;
    if (root == null) return null;
    final region = agentConfirm(root);
    final byId = {
      for (final option in component.controller.options)
        optionId(option.value): option,
    };
    final items = <AgentItem>[];
    final nodes = root.querySelectorAll('[role=option]');
    for (var i = 0; i < nodes.length; i++) {
      final node = nodes.item(i) as web.HTMLElement;
      if (node.closest('[role=listbox]') != root ||
          !visibleObservationChoice(node)) {
        continue;
      }
      final option = byId.remove(node.id);
      if (option == null) continue;
      final item = option.agentItem;
      items.add(
        AgentItem(
          item.value,
          item.label,
          disabled: item.disabled,
          confirm: agentChoiceConfirm(node, region) ?? item.confirm,
        ),
      );
    }
    return items;
  }

  @override
  Component build(BuildContext context) {
    final c = component.controller;
    if (kIsWeb) {
      c.hidesOption = optionsHiddenIn(
        () => list.currentNode,
        (value) => switch (list.currentNode) {
          final root? => elementInTree(root, optionId(value)),
          null => null,
        },
      );
    }
    observation.bind(
      SdkObservationScope.of(context, placement: observation),
      c,
      items: () => c.options
          .where((option) => !hides(option.value))
          .map((option) => option.agentItem),
      renderedItems: renderedItems,
      stepConfirms: heldConfirms,
      component: 'listbox',
      extraActions: () => c.observationActions(hides: hides),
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
        if (kIsWeb) {
          context.binding.addPostFrameCallback(() {
            if (!mounted) return;
            proxy.currentNode?.checked = c.value.isNotEmpty;
            revealInitialRow();
            followHighlight();
          });
        }
        final highlighted = component.virtualFocus && !focusInside
            ? null
            : c.active;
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
              'data-orientation': component.horizontal
                  ? 'horizontal'
                  : 'vertical',
              if (c.multiple) 'aria-multiselectable': 'true',
              if (c.disabled) ...{'aria-disabled': 'true', 'data-disabled': ''},
              if (c.readOnly) 'aria-readonly': 'true',
              if (highlighted case final active? when component.virtualFocus)
                'aria-activedescendant': optionId(active),
            },
            events: {
              if (component.virtualFocus) ...{
                'focusin': (_) {
                  if (!focusInside) setState(() => focusInside = true);
                },
                'focusout': (e) {
                  final next = (e as web.FocusEvent).relatedTarget;
                  if (next != null &&
                      next.isA<web.Node>() &&
                      list.currentNode?.contains(next as web.Node) == true) {
                    return;
                  }
                  if (focusInside) setState(() => focusInside = false);
                },
              },
              'keydown': (e) {
                // A keydown with no key, like the one autofill sends, isn't a key.
                if (!isKeyEvent(e)) return;
                final k = e as web.KeyboardEvent;
                if (proxy.currentNode?.matches(':disabled') == true ||
                    k.isComposing ||
                    k.altKey ||
                    k.defaultPrevented) {
                  return;
                }
                final node = k.currentTarget as web.HTMLElement;
                final target = k.target;
                if (target != null &&
                    target.isA<web.Element>() &&
                    (target as web.Element).closest('[role=listbox]') != node) {
                  return;
                }
                // A scroll picker pages by what fits in view.
                if ((k.key == 'PageDown' || k.key == 'PageUp') &&
                    pagedElsewhere(node)) {
                  return;
                }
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
                      if (!component.virtualFocus) {
                        item.focus(web.FocusOptions(preventScroll: true));
                      }
                      if (component.keepInView) {
                        revealListOption(
                          item,
                          node,
                          horizontal: component.horizontal,
                        );
                        revealInWindow(item, node);
                      }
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
                  if (highlighted == o.value) 'data-active': '',
                },
                events: {
                  // The pointer moves the highlight, but not onto a disabled option.
                  // Focus on an option moves the highlight with it.
                  if (!component.virtualFocus)
                    'focus': (_) => c.highlight(o.value),
                  if (component.virtualFocus)
                    'pointermove': (e) {
                      if ((e as web.PointerEvent).pointerType == 'touch' ||
                          c.disabled) {
                        return;
                      }
                      c.highlight(o.value);
                    },
                  'mousedown': (e) {
                    if ((e as web.MouseEvent).shiftKey) e.preventDefault();
                  },
                  'click': (e) {
                    if (c.disabled ||
                        o.disabled ||
                        proxy.currentNode?.matches(':disabled') == true) {
                      return;
                    }
                    final k = e as web.MouseEvent;
                    (web.document.getElementById(
                      component.virtualFocus ? component.id : optionId(o.value),
                    ) as web.HTMLElement?)?.focus();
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
              'style': 'position:absolute;width:1px;height:1px;clip-path:inset(50%);pointer-events:none',
              if (component.form case final form?) 'form': form,
            },
            events: {
              'invalid': (e) {
                e.preventDefault();
                (web.document.getElementById(
                  !component.virtualFocus && c.active != null
                      ? optionId(c.active!)
                      : component.id,
                ) as web.HTMLElement?)?.focus();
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
