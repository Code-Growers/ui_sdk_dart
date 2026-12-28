export 'src/selection_model.dart';
export 'src/roving_focus.dart';
export 'src/safe_href.dart';
export 'src/spatial.dart';
export 'src/focus_recovery.dart';
export 'src/layer_stack.dart';
export 'src/cell_range.dart';
export 'src/undo_stack.dart';
export 'src/inline_edit.dart';
export 'src/stick_to_bottom.dart';
export 'src/connect.dart';
export 'src/option_preview.dart';
export 'src/lasso.dart';
export 'src/gesture.dart';
export 'src/grid_focus.dart';
export 'src/drag_pointer.dart';
export 'src/number_keys.dart';
export 'src/number_format.dart';
export 'src/number_scale.dart';
export 'src/span_controller.dart';
export 'src/spans.dart';
export 'src/area.dart';
export 'src/number_range.dart';
export 'src/swipe_actions.dart';
export 'src/overlays.dart';
export 'src/field.dart';
export 'src/spring.dart';
export 'src/pointer_velocity.dart';
export 'src/scroll_picker.dart';
export 'src/primitive_schema.dart';
export 'src/css_color.dart';
export 'src/shortcuts.dart';
export 'src/input_hints.dart';
export 'src/observation.dart';
export 'src/agent_tools.dart';
import 'src/controller.dart';
import 'src/observation.dart';

export "src/check_control.dart";
export "src/check_primitive.dart";
export "src/toggle_group.dart";
export "src/separator.dart";
export "src/image_cropper.dart";
export "src/image_crop.dart";
export "src/color_picker.dart";
export "src/command.dart";
export "src/drawer.dart";
export "src/carousel.dart";
export "src/navigation_menu.dart";
export "src/menubar.dart";
export "src/menu.dart";
export "src/trigger_menu.dart";
export 'src/token_input.dart';
export "src/timeline.dart";
export 'src/avatar.dart';
export 'src/primitive.dart';
export 'src/input_history.dart';
export 'src/hidden_options.dart';
export 'src/list_data.dart';
export 'src/list_input_step.dart';
export 'src/listbox_behavior.dart';
export 'src/pointer_kind.dart';
export 'src/storage.dart';
export 'src/preference.dart';
export 'src/color_scheme.dart';
export 'src/item_icons.dart';
export 'src/popup_presets.dart';
export 'src/toggle_primitive.dart';
export 'src/collapsible.dart';
export 'src/text_match.dart';
export 'src/accordion.dart';
export 'src/controller.dart';
export 'src/devtools.dart';
export 'src/slot_roles.dart';
export 'src/list_composition.dart';
export 'src/async_options.dart' hide ExternalOptionState;
export 'src/list_results_announcement.dart';
export 'src/virtualizer.dart';
export 'src/canvas_viewport.dart';
export 'src/auto_scroll.dart';
export 'src/reorder.dart';
export 'src/repeat_while_held.dart';
export 'src/hold.dart';
export 'src/repeat.dart';
export 'src/transfer.dart';
export 'src/tree_reorder.dart';
export 'src/move.dart';
export 'src/resize.dart';
export 'src/action.dart';
export 'src/pagination.dart';
export 'src/pagination_primitive.dart';
export 'src/text_input_primitive.dart';
export 'src/field_primitive.dart';
export 'src/avatar_button_primitive.dart';
export 'src/otp_input_primitive.dart';
export 'src/scroll_area_primitive.dart';
export 'src/timeline_primitive.dart';
export 'src/resizable_primitive.dart';
export 'src/toast_primitive.dart';
export 'src/listbox_primitive.dart';
export 'src/carousel_primitive.dart';
export 'src/waterfall_primitive.dart';
export 'src/tree_primitive.dart';
export 'src/menu_primitive.dart';
export 'src/menubar_primitive.dart';
export 'src/navigation_menu_primitive.dart';
export 'src/trigger_menu_primitive.dart';
export 'src/select_primitive.dart';
export 'src/combobox_primitive.dart';
export 'src/command_primitive.dart';
export 'src/date_input_primitive.dart';
export 'src/date_picker_primitive.dart';
export 'src/color_picker_primitive.dart';
export 'src/file_input_primitive.dart';
export 'src/image_cropper_primitive.dart';
export 'src/token_input_primitive.dart';
export "src/calendar.dart";
export "src/iso_date.dart";
export "src/tree.dart";
export "src/toolbar.dart";
export "src/popover.dart";
export "src/toast.dart";
export "src/resizable.dart";
export "src/scroll_area.dart";
export "src/hover_popup.dart";
export "src/waterfall.dart";
export "src/otp_input.dart";
export "src/number_input.dart";
export "src/number_input_primitive.dart";
export "src/number_parse.dart";
export "src/number_precision.dart" show decimalsOf;
export "src/text_input.dart";
export "src/file_input.dart";
export "src/dialog.dart";
export "src/dialog_primitive.dart";
export "src/popover_primitive.dart";
export "src/combobox.dart";
export "src/listbox.dart";
export "src/date_picker.dart";
export "src/date_input.dart";
export "src/rating.dart";
export "src/rating_primitive.dart";
export "src/radio.dart";
export "src/radio_group_primitive.dart";
export "src/tabs_primitive.dart";
export "src/slider.dart";
export 'src/stepper.dart';
export 'src/stepper_primitive.dart';
export "src/slider_primitive.dart";
export "src/gauge.dart";
export "src/toggle.dart";
export "src/attrs.dart";
export "src/typeahead.dart" show Typeahead, isTypeaheadKey;
export "src/select.dart" hide buildSelectRows;

enum TabMove { previous, next, first, last }

enum TabsOrientation { horizontal, vertical }

enum TabsActivation { manual, automatic }

enum TabChangeReason { itemPress, listNavigation, findInPage, imperative }

/// Selection and roving focus for an ordered collection.
class TabsController with ControllerNotifications {
  TabsController(
    Iterable<String> values, {
    Set<String> disabled = const {},
    String? initial,
    this.orientation = TabsOrientation.horizontal,
    this.activation = TabsActivation.automatic,
    this.controlled = false,
    this.onChange,
    this.loop = true,
  }) : _values = List.unmodifiable(values),
       _disabled = Set.unmodifiable(disabled) {
    if (this.values.any((v) => v.isEmpty) ||
        this.values.toSet().length != this.values.length ||
        !this.values.toSet().containsAll(disabled)) {
      throw ArgumentError(
        'Expected unique nonempty tab values and known disabled values.',
      );
    }
    _enabled = this.values.where((v) => !disabled.contains(v)).toList();
    if (initial != null && !_enabled.contains(initial)) {
      throw ArgumentError.value(initial, 'initial');
    }
    _selected = controlled ? initial : initial ?? _enabled.firstOrNull;
    _focused = _selected ?? _enabled.firstOrNull;
  }

  final TabsOrientation orientation;
  final TabsActivation activation;
  final bool loop, controlled;
  final void Function(ValueChange<String?, TabChangeReason>)? onChange;
  List<String> _values;
  List<String> get values => _values;
  Set<String> _disabled;
  Set<String> get disabled => _disabled;
  late List<String> _enabled;

  void replaceTabs(
    Iterable<String> entries, {
    Set<String> disabled = const {},
  }) {
    final next = List<String>.unmodifiable(entries);
    final keys = next.toSet();
    if (keys.length != next.length ||
        keys.contains('') ||
        !keys.containsAll(disabled)) {
      throw ArgumentError(
        'Expected unique nonempty tab values and known disabled values.',
      );
    }
    final index = values.indexOf(_selected ?? '');
    _values = next;
    _disabled = Set.unmodifiable(disabled);
    _enabled = next.where((value) => !disabled.contains(value)).toList();
    if (!controlled && _selected != null && !_enabled.contains(_selected)) {
      _selected =
          next
              .skip(index.clamp(0, next.length))
              .where(_enabled.contains)
              .firstOrNull ??
          _enabled.lastOrNull;
    }
    if (_focused == null || !keys.contains(_focused)) {
      _focused = keys.contains(_selected) ? _selected : _enabled.firstOrNull;
    }
    notifyListeners();
  }

  String? _selected, _focused;
  String? get selected => _selected;
  String? get focused => _focused;

  void bindObservation(
    ValueObservationBinding<String?> binding,
    ObservationRegistry? registry, {
    String? label,
    required Iterable<AgentItem> Function() items,
    List<String> Function()? resolveSections,

    /// Follows the link of a tab that an agent selected, once the change went
    /// through. A tab that isn't a link needs nothing.
    void Function(String value)? follow,
  }) {
    binding.bind(
      registry,
      this,
      component: 'tabs',
      key: 'value',
      action: 'setValue',
      label: label,
      items: items,
      resolveSections: resolveSections,
      read: () => selected,
      write: (value) {
        if (!select(value)) return false;
        if (value != null && currentChangeSource == ChangeSource.agent) {
          follow?.call(value);
        }
        return true;
      },
      locked: () => false,
      places: () => AgentPlaces.choices(
        items: [
          for (final item in items())
            if (disabled.contains(item.value))
              AgentItem(item.value, item.label, disabled: true)
            else
              item,
        ],
        read: () => selected,
        open: select,
        restore: (saved) =>
            saved is String && (selected == saved || select(saved)),
      ),
      normalizeValue: (input) {
        if (input == null) return null;
        final item = input is String ? AgentItem.resolve(items(), input) : null;
        if (item == null || item.disabled || disabled.contains(item.value)) {
          throw const FormatException(
            'Expected an available tab value or unique label.',
          );
        }
        return item.value;
      },
    );
  }

  bool select(
    String? value, {
    TabChangeReason reason = TabChangeReason.imperative,
  }) {
    if ((value != null && !_enabled.contains(value)) || _selected == value) {
      return false;
    }
    final change = ValueChange(value, reason);
    onChange?.call(change);
    if (change.cancelled) return false;
    if (!controlled) syncSelection(value);
    return true;
  }

  void syncSelection(String? value) {
    if ((value != null && !_enabled.contains(value)) || value == _selected) {
      return;
    }
    _selected = value;
    _focused = value ?? _enabled.firstOrNull;
    notifyListeners();
  }

  void activate(String value) =>
      select(value, reason: TabChangeReason.itemPress);

  void didFocus(String value) {
    if (!values.contains(value) || _focused == value) return;
    _focused = value;
    notifyListeners();
  }

  TabMove? movementForKey(String key, {bool rtl = false}) {
    return switch (key) {
      'Home' => TabMove.first,
      'End' => TabMove.last,
      'ArrowLeft' when orientation == TabsOrientation.horizontal =>
        rtl ? TabMove.next : TabMove.previous,
      'ArrowRight' when orientation == TabsOrientation.horizontal =>
        rtl ? TabMove.previous : TabMove.next,
      'ArrowUp' when orientation == TabsOrientation.vertical =>
        TabMove.previous,
      'ArrowDown' when orientation == TabsOrientation.vertical => TabMove.next,
      _ => null,
    };
  }

  String? move(TabMove move) {
    if (_enabled.isEmpty) return null;
    final index = values.indexOf(_focused ?? '');
    final length = values.length;
    final next =
        values[switch (move) {
          TabMove.first => 0,
          TabMove.last => length - 1,
          TabMove.previous =>
            loop ? (index - 1) % length : (index - 1).clamp(0, length - 1),
          TabMove.next =>
            loop ? (index + 1) % length : (index + 1).clamp(0, length - 1),
        }];
    if (next != _focused) {
      _focused = next;
      if (activation == TabsActivation.automatic &&
          _selected != next &&
          select(next, reason: TabChangeReason.listNavigation) &&
          !controlled) {
        return next;
      }
      notifyListeners();
    }
    return next;
  }
}
