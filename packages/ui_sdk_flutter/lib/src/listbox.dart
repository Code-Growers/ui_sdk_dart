import 'controller_form_field.dart';
import 'option_groups.dart';
import 'observation_choices.dart';
import 'list_option_reveal.dart';
import 'primitive.dart';
import 'field.dart';

import 'dart:ui' show PointerDeviceKind, SemanticsRole;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// A list of options to select one or more from, with typeahead and keyboard
/// navigation.
class SdkListbox extends StatefulWidget {
  const SdkListbox({
    super.key,
    required this.label,
    required this.controller,
    this.horizontal = false,
    this.itemBuilder,
    this.virtualFocus = false,
    this.keepInView = true,
    this.onSaved,
    this.requiredMessage = 'Choose an option.',
  });
  final String label;
  final ListboxController controller;
  final bool horizontal, virtualFocus, keepInView;
  final String requiredMessage;
  final FormFieldSetter<List<String>>? onSaved;
  final Widget Function(SelectOption option, bool selected, bool active)?
  itemBuilder;
  @override
  State<SdkListbox> createState() => _ListboxState();
}

class _ListboxState extends State<SdkListbox> {
  final observation = ValueObservationBinding<List<String>>();
  final field = GlobalKey<FormFieldState<List<String>>>();
  final focusNodes = <String, FocusNode>{};
  bool resetting = false, initialRowShown = false;
  void revealInitialRow() {
    if (!mounted || initialRowShown || widget.controller.options.isEmpty) {
      return;
    }
    final value = widget.controller.value.firstOrNull;
    if (widget.keepInView && value != null) {
      final row = keys[value]?.currentContext;
      if (row == null) return;
      revealListOption(row);
    }
    initialRowShown = true;
  }

  bool get disabled =>
      widget.controller.disabled || SdkFieldSet.disabledOf(context);
  void changed() {
    if (!resetting && field.currentState?.value != widget.controller.value) {
      field.currentState?.didChange(widget.controller.value);
    }
    setState(() {});
  }

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(changed);
  }

  final node = FocusNode(), clock = Stopwatch()..start();
  final keys = <String, GlobalKey>{};
  @override
  void didUpdateWidget(SdkListbox old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      initialRowShown = false;
      old.controller.removeListener(changed);
      widget.controller.addListener(changed);
      keys.removeWhere(
        (k, _) => !widget.controller.options.any((o) => o.value == k),
      );
    }
  }

  @override
  void dispose() {
    observation.dispose();
    widget.controller.removeListener(changed);
    for (final focus in focusNodes.values) {
      focus.dispose();
    }
    node.dispose();
    super.dispose();
  }

  KeyEventResult key(FocusNode _, KeyEvent event) {
    if (disabled ||
        event is KeyUpEvent ||
        HardwareKeyboard.instance.isAltPressed) {
      return KeyEventResult.ignored;
    }
    final kb = HardwareKeyboard.instance, k = event.logicalKey;
    final name =
        {
          LogicalKeyboardKey.arrowUp: 'ArrowUp',
          LogicalKeyboardKey.arrowDown: 'ArrowDown',
          LogicalKeyboardKey.arrowRight: 'ArrowRight',
          LogicalKeyboardKey.arrowLeft: 'ArrowLeft',
          LogicalKeyboardKey.home: 'Home',
          LogicalKeyboardKey.end: 'End',
          LogicalKeyboardKey.pageUp: 'PageUp',
          LogicalKeyboardKey.pageDown: 'PageDown',
          LogicalKeyboardKey.enter: 'Enter',
          LogicalKeyboardKey.space: ' ',
          LogicalKeyboardKey.keyA: 'a',
        }[k] ??
        event.character;
    final c = widget.controller;
    if (name == null ||
        !c.handleKey(
          name,
          shift: kb.isShiftPressed,
          modifier: kb.isMetaPressed || kb.isControlPressed,
          horizontal: widget.horizontal,
          rtl: Directionality.of(context) == TextDirection.rtl,
          elapsed: clock.elapsed,
          labelForSearch: widget.itemBuilder == null
              ? null
              : (option) => choiceSearchLabel(
                  keys[option.value]?.currentContext,
                  option.label,
                ),
        )) {
      return KeyEventResult.ignored;
    }
    final itemContext = keys[c.active]?.currentContext;
    if (!widget.virtualFocus) focusNodes[c.active]?.requestFocus();
    if (widget.keepInView && itemContext != null) revealListOption(itemContext);
    return KeyEventResult.handled;
  }

  Widget item(SelectOption option) {
    final c = widget.controller, enabled = !disabled && !option.disabled;
    final selected = c.value.contains(option.value),
        active = c.active == option.value;
    void choose(bool touch) {
      if (widget.virtualFocus) {
        node.requestFocus();
      } else {
        focusNodes[option.value]?.requestFocus();
      }
      final kb = HardwareKeyboard.instance;
      c.press(
        option.value,
        touch: touch,
        modifier: kb.isControlPressed || kb.isMetaPressed,
        shift: kb.isShiftPressed,
      );
    }

    return Focus(
      key: ValueKey(option.value),
      focusNode: focusNodes.putIfAbsent(option.value, FocusNode.new),
      canRequestFocus: enabled && !widget.virtualFocus,
      skipTraversal: widget.virtualFocus || !active,
      child: Semantics(
        role: SemanticsRole.listItem,
        selected: selected,
        enabled: enabled,
        label: option.label,
        onTap: enabled ? () => choose(true) : null,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTapUp: enabled
              ? (details) => choose(details.kind == PointerDeviceKind.touch)
              : null,
          child: ExcludeSemantics(
            child: KeyedSubtree(
              key: keys.putIfAbsent(option.value, GlobalKey.new),
              child:
                  widget.itemBuilder?.call(option, selected, active) ??
                  Text(option.label),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    if (!initialRowShown) {
      WidgetsBinding.instance.addPostFrameCallback((_) => revealInitialRow());
    }
    observation.bind(
      SdkObservationScope.of(context, placement: observation),
      c,
      items: () => c.options.map((option) => option.agentItem),
      component: 'listbox',
      extraActions: c.observationActions,
      key: 'value',
      action: 'setValue',
      read: () => c.value,
      write: c.setValue,
      locked: () => disabled || c.readOnly,
      label: widget.label,
    );
    return ControllerFormField<List<String>>(
      key: field,
      readValue: () => c.value,
      enabled: !disabled,
      onSaved: (_) => widget.onSaved?.call(c.value),
      validator: (_) =>
          !disabled && !c.readOnly && c.required && c.value.isEmpty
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
      builder: (state) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Focus(
              focusNode: node,
              canRequestFocus: !disabled && widget.virtualFocus,
              onKeyEvent: key,
              child: SingleChildScrollView(
                primary: false,
                scrollDirection: widget.horizontal
                    ? Axis.horizontal
                    : Axis.vertical,
                child: Semantics(
                  role: SemanticsRole.list,
                  container: true,
                  label: widget.label,
                  explicitChildNodes: true,
                  child: Flex(
                    mainAxisSize: MainAxisSize.min,
                    direction: widget.horizontal
                        ? Axis.horizontal
                        : Axis.vertical,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: renderOptionGroups(
                      c.options,
                      item,
                      groupRole: SemanticsRole.list,
                      axis: widget.horizontal ? Axis.horizontal : Axis.vertical,
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (state.errorText case final error?) Text(error),
        ],
      ),
    );
  }
}
