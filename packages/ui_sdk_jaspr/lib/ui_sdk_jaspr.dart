export 'src/drag_pointer.dart';
export 'src/webmcp.dart';
export 'src/dev_events.dart' show installDevEventChecks;
export 'src/findable.dart';
export 'src/layer_styles.dart' show uiSdkLayerCss;
export 'src/presence.dart' show animateIn, animateOut;
export 'src/panel_binding.dart';
export 'src/drag_press.dart' show isDragPress;
export 'src/pointer_drag_session.dart';
export 'src/spans.dart' show SdkSpanBoard, SdkSpanHandle;
export 'src/area.dart' show SdkArea;
export 'src/swipe_actions.dart' show SdkSwipeRow;
export 'src/repeat.dart' show bindRepeat;
export 'src/input_history.dart' show historyKeyOf, inputHistoryKeydown;
export 'src/media_view.dart' show webMediaView;
export 'src/web_storage.dart' show webStorageHost;
export 'src/keep_focus.dart' show keepFocus;
export 'src/hold.dart' show bindHold;
export 'src/scroll_picker.dart'
    show bindScrollPicker, pagedElsewhere, ScrollPickerSelectDetails;
export 'src/reorder.dart';
export 'src/transfer.dart';
export 'src/drag_preview.dart';
export 'src/bind_layer.dart' show bindLayerElement;
export 'src/stick_to_bottom.dart' show connectStickToBottom;
export 'src/auto_scroll.dart';
export 'src/announce.dart' hide listenToAnnouncements;
export 'src/component_validity.dart';
export 'src/resize.dart';
export 'src/move.dart';
export 'src/canvas_viewport.dart';
export 'src/viewport.dart' show bindAvoidKeyboard, bindViewport, ViewportState;
export 'src/overlay_host.dart';
export 'src/portal.dart';
export 'src/popup_focus_target.dart';

import 'src/input_event.dart' show isKeyEvent;

import 'src/disclosure_panel.dart';
import 'src/dom_observation.dart'
    show
        agentChoiceConfirm,
        agentConfirm,
        disabledObservationChoice,
        nativeAccessibleName,
        nativeObservationSections,
        visibleObservationChoice;
import 'src/primitive.dart';
export 'src/virtual_list.dart';
export 'src/matched_text.dart';
export 'src/shortcuts.dart'
    show SdkShortcutHost, SdkShortcutKeys, SdkShortcutScope;
export 'src/env.dart';
export "src/toggle_group.dart";
export "src/image_cropper.dart";
export "src/crop_image.dart";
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
import 'src/selection_indicator.dart';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/web.dart' as web;

export 'src/avatar.dart';
export 'src/separator.dart';
export 'src/primitive.dart' hide enclosingParts, stopBehindModal;
export 'src/dom_part.dart';
export 'src/dialog_layer.dart' show bindPersistentLayer;
export 'src/dialog_part.dart';
export 'src/drawer_part.dart';
export 'src/menu_part.dart';
export 'src/menubar_part.dart';
export 'src/navigation_menu_part.dart';
export 'src/trigger_menu_part.dart';
export 'src/select_part.dart';
export 'src/combobox_part.dart';
export 'src/command_part.dart';
export 'src/date_input_part.dart';
export 'src/date_picker_part.dart';
export 'src/color_picker_part.dart';
export 'src/file_input_part.dart';
export 'src/image_cropper_part.dart';
export 'src/token_input_part.dart';
export 'src/press_keeps_focus.dart';
export 'src/popover_part.dart';
export 'src/dom_observation.dart' show SdkDomObservation;
export 'src/accordion.dart';
export 'src/button.dart';
export 'src/pagination.dart';
export "src/calendar.dart";
export "src/tree.dart";
export "src/toolbar.dart"
    hide JoinedToolbar, joinedToolbar, toolbarGroupDisabled;
export "src/popover.dart";
export "src/toast.dart";
export "src/resizable.dart";
export "src/scroll_area.dart";
export "src/waterfall.dart";
export "src/otp_input.dart";
export "src/number_input.dart";
export "src/field.dart" hide fieldReaches;
export "src/text_input.dart";
export 'src/text_field_adapter.dart' show TextFieldAdapter, TextFieldChange;
export "src/file_input.dart";
export "src/dialog.dart";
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

/// Accessible tab list and panels. Give each instance a unique id.
class SdkTabs extends StatefulComponent {
  const SdkTabs({
    required this.id,
    required this.label,
    required this.controller,
    this.keepMounted = true,
    this.hiddenUntilFound = false,
    this.revealPanelOnFind,
    this.indicator,
    this.followHover = false,
    this.keepPanelMounted,
    this.tabIcon,
    this.mirrorTabIcon,
    this.tabBuilder,
    this.tabHref,
    required this.tabLabel,
    required this.panel,
    super.key,
  });
  final Component? indicator;

  /// A tab with an href renders as a link, which keeps no button `type`. A
  /// press with a modifier key or another button opens it elsewhere and
  /// leaves the selection as it was. One [safeHref] refuses stays a button.
  final String? Function(String value)? tabHref;
  final bool Function(String value)? revealPanelOnFind;
  final String id, label;
  final bool keepMounted, hiddenUntilFound, followHover;
  final Component Function(String value, bool selected)? tabBuilder;
  final TabsController controller;
  final bool Function(String value)? keepPanelMounted, mirrorTabIcon;
  final Component? Function(String value)? tabIcon;
  final String Function(String) tabLabel;
  final Component Function(String) panel;
  @override
  State<SdkTabs> createState() => _TabsState();
}

class _TabsState extends State<SdkTabs> {
  final observation = ValueObservationBinding<String?>();
  final observationRoot = GlobalNodeKey<web.HTMLElement>();
  final tabList = GlobalNodeKey<web.HTMLElement>();
  String? revealed;
  void refresh() {
    setState(() {});
    final selected = component.controller.selected;
    if (kIsWeb && selected != revealed) {
      revealed = selected;
      context.binding.addPostFrameCallback(() => revealTab(selected));
    }
  }

  // Brings the selected tab into view inside a scrolling tab list, scrolling
  // only as far as it takes. The page itself never scrolls.
  void revealTab(String? value) {
    final list = tabList.currentNode;
    final tab = value == null
        ? null
        : web.document.getElementById(id('tab', value));
    if (!mounted || list == null || tab == null || !list.contains(tab)) return;
    if (list.scrollWidth <= list.clientWidth &&
        list.scrollHeight <= list.clientHeight) {
      return;
    }
    final box = list.getBoundingClientRect(),
        rect = tab.getBoundingClientRect();
    final left = box.left + list.clientLeft, top = box.top + list.clientTop;
    if (web.window.getComputedStyle(list).direction == 'rtl') {
      final scrolled = scrollToShow(
        -list.scrollLeft,
        list.clientWidth.toDouble(),
        left + list.clientWidth - rect.right - list.scrollLeft,
        rect.width,
      );
      list.scrollLeft = -scrolled;
    } else {
      list.scrollLeft = scrollToShow(
        list.scrollLeft,
        list.clientWidth.toDouble(),
        rect.left - left + list.scrollLeft,
        rect.width,
      );
    }
    list.scrollTop = scrollToShow(
      list.scrollTop,
      list.clientHeight.toDouble(),
      rect.top - top + list.scrollTop,
      rect.height,
    );
  }

  String id(String part, String value) =>
      '${component.id}-$part-${Uri.encodeComponent(value)}';
  Iterable<AgentItem> observedTabs() sync* {
    final tabs = component.controller;
    if (!kIsWeb) {
      for (final value in tabs.values) {
        yield AgentItem(
          value,
          component.tabLabel(value),
          disabled: tabs.disabled.contains(value),
        );
      }
      return;
    }
    final list = tabList.currentNode;
    if (list == null) return;
    final region = agentConfirm(list);
    final values = {for (final value in tabs.values) id('tab', value): value};
    final nodes = list.querySelectorAll('[role=tab]');
    for (var i = 0; i < nodes.length; i++) {
      final node = nodes.item(i) as web.HTMLElement;
      if (node.closest('[role=tablist]') != list ||
          !visibleObservationChoice(node)) {
        continue;
      }
      final value = values.remove(node.id);
      if (value == null) continue;
      final name = nativeAccessibleName(node);
      yield AgentItem(
        value,
        name.isEmpty ? value : name,
        disabled:
            tabs.disabled.contains(value) || disabledObservationChoice(node),
        confirm: agentChoiceConfirm(node, region),
      );
    }
  }

  // The link tab an agent's change follows. Its click selects nothing again.
  String? following;
  void follow(String value) {
    final tab = web.document.getElementById(id('tab', value));
    if (tab == null || !tab.matches('a[href]')) return;
    following = value;
    try {
      (tab as web.HTMLElement).click();
    } finally {
      following = null;
    }
  }

  @override
  void dispose() {
    component.controller.removeListener(refresh);
    observation.dispose();
    super.dispose();
  }

  @override
  void didUpdateComponent(SdkTabs oldWidget) {
    super.didUpdateComponent(oldWidget);
    if (oldWidget.controller != component.controller) {
      oldWidget.controller.removeListener(refresh);
      component.controller.addListener(refresh);
    }
  }

  @override
  void initState() {
    super.initState();
    component.controller.addListener(refresh);
  }

  @override
  Component build(BuildContext context) {
    final tabs = component.controller;
    tabs.bindObservation(
      observation,
      SdkObservationScope.of(context, placement: observation),
      items: observedTabs,
      label: component.label,
      follow: follow,
      resolveSections: () =>
          nativeObservationSections(observationRoot.currentNode),
    );
    final icons = {
      for (final value in tabs.values)
        if (component.tabIcon?.call(value) case final icon?) value: icon,
    };
    bool keepMounted(String value) =>
        component.keepPanelMounted?.call(value) ?? component.keepMounted;
    bool revealOnFind(String value) =>
        component.revealPanelOnFind?.call(value) ?? component.hiddenUntilFound;
    return div(key: observationRoot, id: component.id, [
      if (component.mirrorTabIcon != null && icons.isNotEmpty)
        Component.element(
          tag: 'style',
          children: [
            .text(
              '@layer ui-sdk {:where([data-slot=tabs-tab-icon][data-mirror]) {display:inline-block} :where([data-slot=tabs-tab-icon][data-mirror]:dir(rtl)) {scale:-1 1}}',
            ),
          ],
        ),
      div(
        key: tabList,
        attributes: {
          'role': 'tablist',
          'aria-label': component.label,
          'aria-orientation': tabs.orientation.name,
          if (icons.isNotEmpty) 'data-has-icons': '',
        },
        [
          SelectionIndicator(
            id: '${component.id}-indicator',
            slot: 'tabs-indicator',
            prefix: 'active-tab',
            item: '[role=tab]',
            selected: '[role=tab][data-selected]',
            vertical: tabs.orientation == TabsOrientation.vertical,
            followHover: component.followHover,
            child: component.indicator,
          ),
          for (final v in tabs.values)
            Component.element(
              tag: safeHref(component.tabHref?.call(v)) == null
                  ? 'button'
                  : 'a',
              id: id('tab', v),
              attributes: {
                if (safeHref(component.tabHref?.call(v)) case final href?)
                  'href': href
                else
                  'type': 'button',
                'role': 'tab',
                if (icons.containsKey(v)) 'data-has-icon': '',
                if (tabs.disabled.contains(v)) 'aria-disabled': 'true',
                if (tabs.disabled.contains(v)) 'data-disabled': '',
                if (tabs.selected == v) 'data-selected': '',
                'aria-selected': '${v == tabs.selected}',
                'tabindex': v == tabs.focused ? '0' : '-1',
                if (keepMounted(v) || revealOnFind(v) || v == tabs.selected)
                  'aria-controls': id('panel', v),
              },
              events: {
                'click': (event) {
                  final press = event as web.MouseEvent,
                      el = event.currentTarget as web.HTMLElement;
                  if (el.matches('a[href]')) {
                    if (tabs.disabled.contains(v)) {
                      // A disabled link must not navigate either.
                      press.preventDefault();
                      return;
                    }
                    if (press.metaKey ||
                        press.ctrlKey ||
                        press.shiftKey ||
                        press.altKey ||
                        press.button != 0 ||
                        (el.getAttribute('target') ?? '_self') != '_self' ||
                        el.hasAttribute('download')) {
                      return;
                    }
                  }
                  if (following != v) tabs.activate(v);
                },
                'focus': (_) => tabs.didFocus(v),
                'keydown': (event) {
                  // A keydown with no key, like the one autofill sends, isn't a key.
                  if (!isKeyEvent(event)) return;
                  final key = event as web.KeyboardEvent;
                  if (key.altKey || key.defaultPrevented || key.isComposing) {
                    return;
                  }
                  final direction = tabs.movementForKey(
                    key.key,
                    rtl: (key.currentTarget as web.Element).matches(
                      ':dir(rtl)',
                    ),
                  );
                  if (direction == null) return;
                  key.preventDefault();
                  final next = tabs.move(direction);
                  if (next != null) {
                    (web.document.getElementById(
                      id('tab', next),
                    ) as web.HTMLElement?)?.focus();
                  }
                },
              },
              children: [
                if (icons[v] case final icon?)
                  span(
                    attributes: {
                      'aria-hidden': 'true',
                      'data-slot': 'tabs-tab-icon',
                      if (component.mirrorTabIcon?.call(v) == true)
                        'data-mirror': '',
                    },
                    [icon],
                  ),
                component.tabBuilder?.call(v, tabs.selected == v) ??
                    .text(component.tabLabel(v)),
              ],
            ),
        ],
      ),
      for (final v in tabs.values)
        DisclosurePanel(
          key: ValueKey(v),
          id: id('panel', v),
          slot: 'tabs-panel',
          open: v == tabs.selected,
          keepMounted: keepMounted(v),
          hiddenUntilFound: revealOnFind(v),
          attributes: {
            'role': 'tabpanel',
            'tabindex': v == tabs.selected ? '0' : '-1',
            'aria-labelledby': id('tab', v),
          },
          onReveal: (_) => tabs.select(v, reason: TabChangeReason.findInPage),
          builder: () => component.panel(v),
        ),
    ]);
  }
}
