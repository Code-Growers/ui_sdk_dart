import 'dart:async';

import 'shortcuts.dart' show appleShortcuts;
import 'observation_choices.dart';
import 'virtual_list.dart';
import 'disclosure_panel.dart';
import 'field.dart';

import 'dart:ui' show SemanticsRole;

import 'package:flutter/services.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'controller_view.dart';
import 'control.dart'
    show activationInput, activationSource, withActivationSource;

/// A hierarchical list with expandable branches, selection and keyboard
/// navigation.
class SdkTree extends StatefulWidget {
  const SdkTree({
    super.key,
    required this.controller,
    required this.label,
    this.rowBuilder,
    this.keepMounted = false,
    this.keepGroupMounted,
    this.announcement,
    this.duration = Duration.zero,
    this.viewportExtent,
  });

  /// Overrides [keepMounted] for a nested branch. Null uses the tree default.
  final bool? Function(String value)? keepGroupMounted;

  /// Formats screen-reader feedback for a branch. Return null to silence the event.
  final String? Function(TreeAnnouncement)? announcement;

  final double? viewportExtent;
  final TreeController controller;
  final bool keepMounted;

  /// Expansion and collapse duration for nested groups.
  final Duration duration;
  final String label;
  final Widget Function(TreeItem item, bool focused)? rowBuilder;
  @override
  State<SdkTree> createState() => _TreeState();
}

class _TreeState extends State<SdkTree> {
  TreeWindow? window;
  @override
  void initState() {
    super.initState();
    lastFocusRequest = controller.focusRequest;
    controller.addListener(syncReveal);
    controller.addAnnouncementListener(announceBranch);
    if (widget.viewportExtent != null) window = TreeWindow(controller);
  }

  String branchMessage = '';
  Timer? announcementTimer;
  String labelForSearch(String value) => choiceSearchLabel(
    rows[value]?.label.currentContext,
    controller.item(value).label,
  );

  void announceBranch(TreeAnnouncement event) {
    if (event.focusOnly &&
        (!appleShortcuts ||
            !focus.hasFocus ||
            controller.active != event.value)) {
      return;
    }
    final formatter = widget.announcement;
    final rendered = widget.rowBuilder == null
        ? event
        : TreeAnnouncement(
            event.type,
            event.value,
            labelForSearch(event.value),
          );
    final text = formatter == null ? rendered.defaultText : formatter(rendered);
    if (text == null || text.isEmpty) return;
    announcementTimer?.cancel();
    if (branchMessage.isNotEmpty) setState(() => branchMessage = '');
    announcementTimer = Timer(const Duration(milliseconds: 100), () {
      if (mounted) setState(() => branchMessage = text);
    });
  }

  late int lastFocusRequest;
  void syncReveal() {
    final source = controller, active = source.active;
    if (lastFocusRequest == source.focusRequest) return;
    lastFocusRequest = source.focusRequest;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          controller != source ||
          active != source.active ||
          fieldsetDisabled) {
        return;
      }
      final row = rows[active]?.row.currentContext;
      if (row != null) {
        focus.requestFocus();
        Scrollable.ensureVisible(row);
      }
    });
  }

  bool fieldsetDisabled = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    fieldsetDisabled = SdkFieldSet.disabledOf(context);
  }

  final focus = FocusNode();
  final clock = Stopwatch()..start();
  final rows = <String, ({GlobalKey row, GlobalKey label})>{};
  TreeController get controller => widget.controller;

  @override
  void dispose() {
    controller.removeListener(syncReveal);
    controller.removeAnnouncementListener(announceBranch);
    announcementTimer?.cancel();
    window?.dispose();
    focus.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(SdkTree old) {
    super.didUpdateWidget(old);
    if (old.controller != controller) {
      old.controller.removeListener(syncReveal);
      old.controller.removeAnnouncementListener(announceBranch);
      announcementTimer?.cancel();
      branchMessage = '';
      lastFocusRequest = controller.focusRequest;
      controller.addListener(syncReveal);
      controller.addAnnouncementListener(announceBranch);
    }
    if (old.controller != controller ||
        (old.viewportExtent == null) != (widget.viewportExtent == null)) {
      window?.dispose();
      window = widget.viewportExtent == null ? null : TreeWindow(controller);
      rows.clear();
    }
  }

  KeyEventResult handleKey(FocusNode _, KeyEvent event) {
    final keyboard = HardwareKeyboard.instance;
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final key =
        {
          LogicalKeyboardKey.arrowLeft: 'ArrowLeft',
          LogicalKeyboardKey.arrowRight: 'ArrowRight',
          LogicalKeyboardKey.arrowUp: 'ArrowUp',
          LogicalKeyboardKey.arrowDown: 'ArrowDown',
          LogicalKeyboardKey.home: 'Home',
          LogicalKeyboardKey.end: 'End',
          LogicalKeyboardKey.enter: 'Enter',
          LogicalKeyboardKey.space: ' ',
          LogicalKeyboardKey.keyA: 'a',
        }[event.logicalKey] ??
        event.character;
    final requestingController = controller;
    if (key == null ||
        !withActivationSource(
          ChangeSource.keyboard,
          () => requestingController.key(
            key,
            input: activationInput(event),
            rtl: Directionality.of(context) == TextDirection.rtl,
            alt: keyboard.isAltPressed,
            fieldsetDisabled: fieldsetDisabled,
            stillFocused: () =>
                mounted &&
                !fieldsetDisabled &&
                requestingController == controller &&
                focus.hasFocus,
            shift: keyboard.isShiftPressed,
            modifier: keyboard.isMetaPressed || keyboard.isControlPressed,
            event: event,
            elapsed: clock.elapsed,
            labelForSearch: widget.rowBuilder == null ? null : labelForSearch,
          ),
        )) {
      return KeyEventResult.ignored;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final context = rows[controller.active]?.row.currentContext;
      if (context != null) Scrollable.ensureVisible(context);
    });
    return KeyEventResult.handled;
  }

  Widget row(TreeItem item, int depth) {
    final value = item.value,
        enabled = !fieldsetDisabled && !controller.isDisabled(value);
    final selected = controller.isSelected(value),
        focused = focus.hasFocus && controller.active == value;
    final check = controller.checkState(value);
    final keys = rows.putIfAbsent(
      value,
      () => (row: GlobalKey(), label: GlobalKey()),
    );
    void activate(ChangeSource source, [TapUpDetails? event]) {
      focus.requestFocus();
      final keyboard = HardwareKeyboard.instance;
      withActivationSource(
        source,
        () => controller.press(
          value,
          input: activationInput(event),
          shift: keyboard.isShiftPressed,
          modifier: keyboard.isMetaPressed || keyboard.isControlPressed,
        ),
      );
    }

    Widget indicator(String text, VoidCallback action) => GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: enabled
          ? () {
              focus.requestFocus();
              controller.focus(value);
              action();
            }
          : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Text(text),
      ),
    );
    return Column(
      key: ValueKey(value),
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          key: keys.row,
          container: true,
          role: SemanticsRole.listItem,
          label: item.label,
          value: controller.loading(value) || controller.pending(value)
              ? 'Loading'
              : controller.loadError(value) != null ||
                    controller.actionError(value) != null
              ? 'Unable to load children'
              : null,
          enabled: enabled,
          focused: focused,
          focusable:
              !fieldsetDisabled &&
              (enabled || controller.focusableWhenDisabled),
          selected: controller.mode == TreeMode.none ? null : selected,
          expanded: item.branch ? controller.isExpanded(value) : null,
          checked: controller.checkable ? check == CheckState.checked : null,
          mixed: controller.checkable ? check == CheckState.mixed : null,
          onTap: enabled ? () => activate(ChangeSource.virtual) : null,
          onExpand: item.branch && enabled && !controller.isExpanded(value)
              ? () => controller.toggleBranch(value)
              : null,
          onCollapse: item.branch && enabled && controller.isExpanded(value)
              ? () => controller.toggleBranch(value)
              : null,
          customSemanticsActions: controller.checkable && enabled
              ? {
                  CustomSemanticsAction(
                    label: check == CheckState.checked ? 'Uncheck' : 'Check',
                  ): () =>
                      controller.toggleCheck(value),
                }
              : null,
          child: ExcludeSemantics(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: enabled
                  ? (details) =>
                        activate(activationSource(details.kind), details)
                  : null,
              child: Padding(
                padding: EdgeInsetsDirectional.only(start: 16.0 * depth),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (item.branch)
                      indicator(
                        controller.isExpanded(value) ? '▾' : '▸',
                        () => controller.toggleBranch(
                          value,
                          recursive: HardwareKeyboard.instance.isAltPressed,
                        ),
                      ),
                    if (controller.checkable)
                      indicator(switch (check) {
                        CheckState.checked => '☑',
                        CheckState.mixed => '⊟',
                        CheckState.unchecked => '☐',
                      }, () => controller.toggleCheck(value)),
                    if (widget.rowBuilder case final builder?)
                      KeyedSubtree(
                        key: keys.label,
                        child: builder(item, focused),
                      )
                    else
                      Text(
                        item.label,
                        style: TextStyle(
                          decoration: focused ? TextDecoration.underline : null,
                          fontWeight: selected ? FontWeight.bold : null,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (window == null && item.branch)
          DisclosurePanel(
            key: ValueKey(value),
            open: controller.isExpanded(value),
            keepMounted:
                widget.keepGroupMounted?.call(value) ?? widget.keepMounted,
            duration: widget.duration,
            focusTrigger: focus.requestFocus,
            builder: (_) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final child in item.children!) row(child, depth + 1),
              ],
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => ControllerView<List<String>>(
    controller: controller,
    bindObservation: (binding, registry) => binding.bind(
      registry,
      controller,
      component: 'tree',
      extraActions: controller.observationActions,
      explainRefusal: controller.agentRefusal,
      items: () =>
          controller.observationItems(disabledByAncestor: fieldsetDisabled),
      renderedItems: () => controller.observationItems(
        values: controller.visible.where(
          (v) => rows[v]?.row.currentContext != null,
        ),
        disabledByAncestor: fieldsetDisabled,
      ),
      stepItems: controller.observationChanges,
      key: 'selected',
      action: 'setSelected',
      read: () => controller.selected,
      write: (values) =>
          values.toSet().length == values.length &&
          values.every(controller.containsItem) &&
          {...values, ...controller.selected}.every(
            (id) =>
                values.contains(id) == controller.selected.contains(id) ||
                !controller.isDisabled(id),
          ) &&
          controller.setSelected(values),
      locked: () => controller.disabled || fieldsetDisabled,
      label: widget.label,
    ),
    builder: () => Focus(
      focusNode: focus,
      canRequestFocus: controller.active != null && !fieldsetDisabled,
      onKeyEvent: handleKey,
      onFocusChange: (focused) {
        if (!focused) controller.cancelPendingNavigation();
        setState(() {});
      },
      child: Semantics(
        container: true,
        role: SemanticsRole.list,
        enabled: controller.disabled || fieldsetDisabled ? false : null,
        label: widget.label,
        explicitChildNodes: true,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (window case final view?)
              SdkVirtualList(
                childrenRole: SemanticsRole.list,
                controller: view.layout,
                label: widget.label,
                extent: widget.viewportExtent!,
                itemBuilder: (entry) {
                  final r = view.rows[entry.index];
                  return row(r.item, r.level - 1);
                },
              )
            else
              for (final item in controller.roots) row(item, 0),
            Semantics(
              container: true,
              liveRegion: true,
              label: branchMessage,
              child: const SizedBox.shrink(),
            ),
            if (controller.announcement.isNotEmpty)
              Semantics(liveRegion: true, child: Text(controller.announcement)),
          ],
        ),
      ),
    ),
  );
}
