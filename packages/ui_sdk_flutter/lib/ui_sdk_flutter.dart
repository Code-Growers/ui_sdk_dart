/// Agent-first UI for Flutter.
///
/// Widgets built on the shared `ui_sdk_core` controllers. Wrap them in an
/// [SdkObservationScope] so agents can discover controls, follow app-defined
/// paths and invoke the same actions users do.
library;

export 'src/agent_tools.dart';
export 'src/spans.dart' show SdkSpanBoard, SdkSpanHandle;
export 'src/area.dart' show SdkArea;
export 'src/swipe_actions.dart' show SdkSwipeRow;
export 'src/repeat.dart' show SdkRepeat;
export 'src/input_history.dart' show flutterHistoryKey, inputHistoryKeyEvent;
export 'src/hold.dart' show SdkHold;
export 'src/reorder.dart';
export 'src/transfer.dart';
export 'src/drag_preview.dart';
export 'src/auto_scroll.dart';
export 'src/resize.dart';
export 'src/move.dart';
export 'src/canvas_viewport.dart';
export 'src/overlay_host.dart';
export 'src/persistent_overlay.dart' show PersistentOverlay;
import 'src/disclosure_panel.dart';
import 'src/primitive.dart';
import 'src/observation_choices.dart';
export 'src/virtual_list.dart';
export 'src/matched_text.dart';
export 'src/shortcuts.dart' show SdkShortcutHost;
export "src/toggle_group.dart";
export "src/image_cropper.dart";
export "src/color_picker.dart";
export "src/command.dart";
export "src/drawer.dart";
export "src/carousel.dart";
export "src/navigation_menu.dart";
export "src/menubar.dart";
export "src/menu.dart";
export "src/trigger_menu.dart";
export "src/token_input.dart";
export "src/timeline.dart";

import "dart:ui" show SemanticsRole;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

export 'src/avatar.dart';
export 'src/separator.dart';
export 'src/primitive.dart' hide enclosingParts;
export 'src/accordion.dart';
export 'src/button.dart';
export 'src/pagination.dart';
export "src/calendar.dart";
export "src/tree.dart";
export "src/toolbar.dart"
    hide
        JoinedToolbar,
        JoinedToolbarMember,
        joinedToolbar,
        toolbarGroupDisabled;
export "src/popover.dart";
export "src/toast.dart";
export "src/resizable.dart";
export "src/scroll_area.dart";
export "src/waterfall.dart";
export "src/otp_input.dart";
export "src/number_input.dart";
export "src/field.dart";
export "src/text_input.dart";
export "src/file_input.dart";
export "src/dialog.dart";
export "src/dialog_part.dart";
export "src/drawer_part.dart";
export "src/menu_part.dart";
export "src/menubar_part.dart";
export "src/navigation_menu_part.dart";
export "src/trigger_menu_part.dart";
export "src/select_part.dart";
export "src/combobox_part.dart";
export "src/command_part.dart";
export "src/date_input_part.dart";
export "src/date_picker_part.dart";
export "src/color_picker_part.dart";
export "src/file_input_part.dart";
export "src/native_file.dart" show SdkNativeFile;
export "src/image_cropper_part.dart";
export "src/token_input_part.dart";
export "src/popover_part.dart";
export "src/combobox.dart";
export "src/listbox.dart";
export "src/date_picker.dart";
export "src/date_input.dart";
export "src/rating.dart";
export "src/radio.dart";
export "src/segmented_control.dart";
export "src/slider.dart";
export 'src/stepper.dart';

export 'package:ui_sdk_core/ui_sdk_core.dart';

export "src/select.dart";
export "src/gauges.dart";
export "src/toggles.dart";

/// Manually activated horizontal tabs with caller-supplied tab and panel widgets.
class SdkTabs extends StatefulWidget {
  const SdkTabs({
    required this.controller,
    required this.tabBuilder,
    required this.panelBuilder,
    this.keepMounted = false,
    this.followHover = false,
    this.keepPanelMounted,
    this.tabIcon,
    this.mirrorTabIcon,
    this.label,
    this.transitionDuration = Duration.zero,
    this.indicatorBuilder,
    super.key,
  });
  final String? label;
  final Duration transitionDuration;
  final TabsController controller;
  final bool Function(String value)? keepPanelMounted, mirrorTabIcon;
  final Widget? Function(String value)? tabIcon;
  final bool keepMounted, followHover;
  final Widget Function(String value)? indicatorBuilder;
  final Widget Function(String value, bool selected, bool focused) tabBuilder;
  final Widget Function(String value) panelBuilder;
  @override
  State<SdkTabs> createState() => _TabsState();
}

class _TabsState extends State<SdkTabs> {
  final observation = ValueObservationBinding<String?>();
  String? hovered;
  void refresh() {
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      for (final value in nodes.keys.toList()) {
        if (!widget.controller.values.contains(value)) {
          nodes.remove(value)?.dispose();
        }
      }
    });
  }

  final nodes = <String, FocusNode>{};
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(refresh);
  }

  @override
  void didUpdateWidget(SdkTabs oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(refresh);
      widget.controller.addListener(refresh);
    }
    if (oldWidget.controller != widget.controller || !widget.followHover) {
      hovered = null;
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(refresh);
    for (final node in nodes.values) {
      node.dispose();
    }
    observation.dispose();
    super.dispose();
  }

  Iterable<AgentItem> observedTabs() sync* {
    final tabs = widget.controller;
    for (final value in tabs.values) {
      final context = nodes[value]?.context;
      if (context == null || !context.mounted) continue;
      final label = mountedChoiceLabel(context);
      yield AgentItem(
        value,
        label.isEmpty ? value : label,
        disabled: tabs.disabled.contains(value),
      );
    }
  }

  Widget tabContent(String value, bool selected, bool focused) {
    final label = widget.tabBuilder(value, selected, focused);
    final icon = widget.tabIcon?.call(value);
    if (icon == null) return label;
    final mirror =
        widget.mirrorTabIcon?.call(value) == true &&
        Directionality.of(context) == TextDirection.rtl;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(
          child: mirror ? Transform.flip(flipX: true, child: icon) : icon,
        ),
        label,
      ],
    );
  }

  Widget tab(String value) {
    final tabs = widget.controller;
    final node = nodes.putIfAbsent(value, FocusNode.new);
    final enabled = !tabs.disabled.contains(value);
    void activate() {
      node.requestFocus();
      tabs.activate(value);
    }

    return Semantics(
      role: SemanticsRole.tab,
      selected: value == tabs.selected,
      enabled: enabled,
      onTap: enabled ? activate : null,
      child: Focus(
        focusNode: node,
        canRequestFocus: true,
        skipTraversal: tabs.focused != value,
        onFocusChange: (focused) {
          if (!mounted) return;
          if (focused && identical(widget.controller, tabs)) {
            tabs.didFocus(value);
          }
          setState(() {});
        },
        onKeyEvent: (_, event) {
          if (event is KeyUpEvent) return KeyEventResult.ignored;
          final key = event.logicalKey;
          if (key == LogicalKeyboardKey.enter ||
              key == LogicalKeyboardKey.space) {
            activate();
            return KeyEventResult.handled;
          }
          if (HardwareKeyboard.instance.isAltPressed) {
            return KeyEventResult.ignored;
          }
          final name = {
            LogicalKeyboardKey.arrowLeft: 'ArrowLeft',
            LogicalKeyboardKey.arrowRight: 'ArrowRight',
            LogicalKeyboardKey.arrowUp: 'ArrowUp',
            LogicalKeyboardKey.arrowDown: 'ArrowDown',
            LogicalKeyboardKey.home: 'Home',
            LogicalKeyboardKey.end: 'End',
          }[key];
          final movement = tabs.movementForKey(
            name ?? '',
            rtl: Directionality.of(context) == TextDirection.rtl,
          );
          if (movement == null) return KeyEventResult.ignored;
          final target = tabs.move(movement);
          nodes[target]?.requestFocus();
          return KeyEventResult.handled;
        },
        child: GestureDetector(
          excludeFromSemantics: true,
          onTap: enabled ? activate : null,
          child: MouseRegion(
            onEnter: (_) {
              if (widget.followHover && enabled) {
                setState(() => hovered = value);
              }
            },
            onExit: (_) {
              if (hovered == value) setState(() => hovered = null);
            },
            child: Stack(
              children: [
                if (widget.indicatorBuilder case final indicator?
                    when (hovered ?? tabs.selected) == value)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: ExcludeSemantics(child: indicator(value)),
                    ),
                  ),
                KeyedSubtree(
                  key: const ValueKey('tab-content'),
                  child: tabContent(
                    value,
                    value == tabs.selected,
                    node.hasFocus,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tabs = widget.controller;
    tabs.bindObservation(
      observation,
      SdkObservationScope.of(context, placement: observation),
      items: observedTabs,
      label: widget.label,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          role: SemanticsRole.tabBar,
          label: widget.label,
          child: Flex(
            direction: tabs.orientation == TabsOrientation.vertical
                ? Axis.vertical
                : Axis.horizontal,
            mainAxisSize: MainAxisSize.min,
            children: [for (final value in tabs.values) tab(value)],
          ),
        ),
        for (final value in tabs.values)
          DisclosurePanel(
            key: ValueKey(value),
            open: value == tabs.selected,
            keepMounted:
                widget.keepPanelMounted?.call(value) ?? widget.keepMounted,
            duration: widget.transitionDuration,
            builder: (_) => Semantics(
              role: SemanticsRole.tabPanel,
              child: widget.panelBuilder(value),
            ),
          ),
      ],
    );
  }
}
