import 'primitive.dart';
import 'observation_choices.dart';
import 'toolbar.dart'
    show
        JoinedToolbar,
        JoinedToolbarMember,
        joinedToolbar,
        toolbarGroupDisabled;

import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'controller_view.dart';
import 'controller_form_field.dart';
import 'field.dart' show SdkFieldSet;

/// A set of radio buttons where one value is chosen.
class SdkRadioGroup<T extends Object> extends StatefulWidget {
  const SdkRadioGroup({
    super.key,
    this.label = '',
    required this.controller,
    required this.itemBuilder,
    this.observationComponent = 'radio',
    this.itemLabel,
    this.indicatorBuilder,
    this.keepIndicatorMounted = false,
    this.vertical = false,
    this.layoutBuilder,
    this.required = false,
    this.requiredMessage = "Choose an option.",
    this.onSaved,
  });
  final bool vertical, required, keepIndicatorMounted;
  final String requiredMessage;
  final FormFieldSetter<T>? onSaved;
  final List<Widget> Function(Widget Function(T) radio)? layoutBuilder;
  final String label;
  final String observationComponent;
  final RadioController<T> controller;
  final Widget Function(T value, bool checked, bool focused) itemBuilder;
  final Widget Function(T value, bool checked)? indicatorBuilder;
  final String Function(T)? itemLabel;
  @override
  State<SdkRadioGroup<T>> createState() => _RadioState<T>();
}

class _RadioState<T extends Object> extends State<SdkRadioGroup<T>> {
  final observation = ValueObservationBinding<T?>();

  final nodes = <T, FocusNode>{};
  JoinedToolbar? toolbar;
  bool toolbarDisabled = false;
  final joined = <T, String>{};
  static int nextGroup = 0;
  late final group = ++nextGroup;
  int nextMember = 0;

  void syncToolbar() {
    final next = widget.observationComponent == 'segmented-control'
        ? joinedToolbar(context)
        : null;
    for (final value in joined.keys.toList()) {
      if (!identical(next, toolbar) ||
          !widget.controller.items.contains(value)) {
        toolbar?.leave(joined.remove(value)!);
      }
    }
    toolbar = next;
    toolbarDisabled =
        next != null && (next.disabled || toolbarGroupDisabled(context));
  }

  int request = 0;
  final field = GlobalKey<FormFieldState<T>>();
  bool resetting = false;
  void handleFocus() {
    final c = widget.controller;
    if (!resetting && c.value != field.currentState?.value) {
      field.currentState?.didChange(c.value);
    }
    if (request != c.focusRequest) {
      request = c.focusRequest;
      nodes[c.tabStop]?.requestFocus();
    }
  }

  void listen() {
    request = widget.controller.focusRequest;
    widget.controller.addListener(handleFocus);
  }

  @override
  void initState() {
    super.initState();
    listen();
  }

  @override
  void didUpdateWidget(SdkRadioGroup<T> old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(handleFocus);
      listen();
    }
    for (final v
        in nodes.keys
            .where((k) => !widget.controller.items.contains(k))
            .toList()) {
      nodes.remove(v)!.dispose();
    }
  }

  @override
  void dispose() {
    for (final member in joined.values) {
      toolbar?.leave(member);
    }
    observation.dispose();
    widget.controller.removeListener(handleFocus);
    for (final n in nodes.values) {
      n.dispose();
    }
    super.dispose();
  }

  Iterable<MapEntry<T, AgentItem>> observedChoices(bool disabled) {
    final contexts = {
      for (final entry in nodes.entries)
        if (entry.value.context case final context? when context.mounted)
          context: entry.key,
    };
    final choices = <MapEntry<T, AgentItem>>[];
    void collect(Element element) {
      if (excludesObservedChoice(element.widget) ||
          element.widget is SdkRadioGroup) {
        return;
      }
      final value = contexts[element];
      if (value == null) {
        element.visitChildElements(collect);
        return;
      }
      final label =
          widget.itemLabel?.call(value) ?? mountedChoiceLabel(element);
      final key = value.toString();
      choices.add(
        MapEntry(
          value,
          AgentItem(
            key,
            label.isEmpty ? key : label,
            disabled: !widget.controller.enabled(value) || disabled,
          ),
        ),
      );
    }

    context.visitChildElements(collect);
    return choices;
  }

  T? focusedItem;
  Widget item(T value) {
    final c = widget.controller, node = nodes.putIfAbsent(value, FocusNode.new);
    final checked = c.value == value,
        enabled =
            c.enabled(value) &&
            !SdkFieldSet.disabledOf(context) &&
            !toolbarDisabled;
    final joint = toolbar;
    final member = joint == null
        ? null
        : joined.putIfAbsent(value, () => 'sdk-segment:$group:${++nextMember}');
    final entry = member == null
        ? null
        : ToolbarItem.button(
            member,
            widget.itemLabel?.call(value) ?? value.toString(),
            disabled: !enabled,
          );
    if (entry != null) joint!.join(member!, entry, node.requestFocus);
    void press() {
      node.requestFocus();
      c.press(value);
    }

    final label = widget.itemBuilder(value, checked, node.hasFocus);
    final indicator = checked || widget.keepIndicatorMounted
        ? widget.indicatorBuilder?.call(value, checked)
        : null;
    final control = Semantics(
      checked: checked,
      inMutuallyExclusiveGroup: true,
      enabled: enabled,
      readOnly: c.readOnly,
      label: widget.itemLabel?.call(value),
      onTap: enabled && !c.readOnly ? press : null,
      child: Focus(
        focusNode: node,
        canRequestFocus: enabled,
        skipTraversal: member == null
            ? value != (focusedItem ?? c.tabStop)
            : !joint!.tabStop(member),
        onFocusChange: (focused) {
          if (focused && member != null) joint!.didFocus(member);
          if (focused) {
            focusedItem = value;
          } else if (focusedItem == value) {
            focusedItem = null;
          }
          if (mounted) setState(() {});
        },
        onKeyEvent: (_, event) {
          if (event is KeyUpEvent) return KeyEventResult.ignored;
          final key = event.logicalKey;
          if (key == LogicalKeyboardKey.space) {
            press();
            return KeyEventResult.handled;
          }
          if (HardwareKeyboard.instance.isAltPressed) {
            return KeyEventResult.ignored;
          }
          final rtl = Directionality.of(context) == TextDirection.rtl;
          if (member != null) {
            final movement = switch (key) {
              LogicalKeyboardKey.home => 'Home',
              LogicalKeyboardKey.end => 'End',
              LogicalKeyboardKey.arrowUp => 'ArrowUp',
              LogicalKeyboardKey.arrowDown => 'ArrowDown',
              LogicalKeyboardKey.arrowLeft => 'ArrowLeft',
              LogicalKeyboardKey.arrowRight => 'ArrowRight',
              _ => null,
            };
            return movement != null &&
                    joint!.move(
                      member,
                      movement,
                      rtl: rtl,
                      modified:
                          HardwareKeyboard.instance.isControlPressed ||
                          HardwareKeyboard.instance.isMetaPressed,
                    )
                ? KeyEventResult.handled
                : KeyEventResult.ignored;
          }
          final delta = {
            LogicalKeyboardKey.home: -1,
            LogicalKeyboardKey.end: 1,
            LogicalKeyboardKey.arrowUp: -1,
            LogicalKeyboardKey.arrowDown: 1,
            LogicalKeyboardKey.arrowLeft: rtl ? 1 : -1,
            LogicalKeyboardKey.arrowRight: rtl ? -1 : 1,
          }[key];
          if (delta == null) return KeyEventResult.ignored;
          final target = c.navigate(
            value,
            delta,
            boundary:
                key == LogicalKeyboardKey.home || key == LogicalKeyboardKey.end,
          );
          nodes[target]?.requestFocus();
          return KeyEventResult.handled;
        },
        child: GestureDetector(
          excludeFromSemantics: true,
          onTap: enabled ? press : null,
          child: indicator == null
              ? label
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ExcludeSemantics(child: IgnorePointer(child: indicator)),
                    label,
                  ],
                ),
        ),
      ),
    );
    return entry == null
        ? control
        : JoinedToolbarMember(toolbar: joint!, item: entry, child: control);
  }

  @override
  Widget build(BuildContext context) {
    syncToolbar();
    final m = widget.controller;
    final disabled =
        m.disabled || SdkFieldSet.disabledOf(context) || toolbarDisabled;
    final label = widget.label.isEmpty
        ? SdkFieldSet.legendOf(context)
        : widget.label;
    m.bindObservation(
      observation,
      SdkObservationScope.of(context, placement: observation),
      component: widget.observationComponent,
      choices: () => observedChoices(disabled),
      locked: () => disabled || m.readOnly,
      label: widget.label,
      resolveLabel: () => label,
    );

    final c = widget.controller;
    return ControllerFormField<T>(
      key: field,
      enabled: !disabled,
      readValue: () => c.value,
      onSaved: (_) => widget.onSaved?.call(c.value),
      validator: (_) => widget.required && !disabled && c.value == null
          ? widget.requiredMessage
          : null,
      resetController: () {
        resetting = true;
        try {
          c.reset();
        } finally {
          resetting = false;
        }
      },
      builder: (form) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ControllerView(
            controller: widget.controller,
            builder: () => Semantics(
              container: true,
              explicitChildNodes: true,
              label: label,
              child: Wrap(
                direction: widget.vertical ? Axis.vertical : Axis.horizontal,
                children:
                    widget.layoutBuilder?.call(item) ??
                    [for (final value in widget.controller.items) item(value)],
              ),
            ),
          ),
          if (form.errorText case final error?)
            Semantics(liveRegion: true, child: Text(error)),
        ],
      ),
    );
  }
}
