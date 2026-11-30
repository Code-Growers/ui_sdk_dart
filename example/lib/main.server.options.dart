// dart format off
// ignore_for_file: type=lint

// GENERATED FILE, DO NOT MODIFY
// Generated with jaspr_builder

import 'package:jaspr/server.dart';
import 'package:tabs_example/accordion_demo.dart' as _accordion_demo;
import 'package:tabs_example/calendar_demo.dart' as _calendar_demo;
import 'package:tabs_example/carousel_demo.dart' as _carousel_demo;
import 'package:tabs_example/choice_demo.dart' as _choice_demo;
import 'package:tabs_example/color_picker_demo.dart' as _color_picker_demo;
import 'package:tabs_example/command_demo.dart' as _command_demo;
import 'package:tabs_example/controls_demo.dart' as _controls_demo;
import 'package:tabs_example/date_input_demo.dart' as _date_input_demo;
import 'package:tabs_example/date_picker_demo.dart' as _date_picker_demo;
import 'package:tabs_example/demo.dart' as _demo;
import 'package:tabs_example/dialog_demo.dart' as _dialog_demo;
import 'package:tabs_example/drawer_demo.dart' as _drawer_demo;
import 'package:tabs_example/image_cropper_demo.dart' as _image_cropper_demo;
import 'package:tabs_example/input_demo.dart' as _input_demo;
import 'package:tabs_example/listbox_demo.dart' as _listbox_demo;
import 'package:tabs_example/menu_demo.dart' as _menu_demo;
import 'package:tabs_example/pagination_demo.dart' as _pagination_demo;
import 'package:tabs_example/popover_demo.dart' as _popover_demo;
import 'package:tabs_example/primitive_demo.dart' as _primitive_demo;
import 'package:tabs_example/resizable_demo.dart' as _resizable_demo;
import 'package:tabs_example/scroll_area_demo.dart' as _scroll_area_demo;
import 'package:tabs_example/select_demo.dart' as _select_demo;
import 'package:tabs_example/slider_demo.dart' as _slider_demo;
import 'package:tabs_example/suggestions_demo.dart' as _suggestions_demo;
import 'package:tabs_example/timeline_demo.dart' as _timeline_demo;
import 'package:tabs_example/toast_demo.dart' as _toast_demo;
import 'package:tabs_example/token_input_demo.dart' as _token_input_demo;
import 'package:tabs_example/tree_demo.dart' as _tree_demo;
import 'package:tabs_example/waterfall_demo.dart' as _waterfall_demo;

/// Default [ServerOptions] for use with your Jaspr project.
///
/// Use this to initialize Jaspr **before** calling [runApp].
///
/// Example:
/// ```dart
/// import 'main.server.options.dart';
///
/// void main() {
///   Jaspr.initializeApp(
///     options: defaultServerOptions,
///   );
///
///   runApp(...);
/// }
/// ```
ServerOptions get defaultServerOptions => ServerOptions(
  clientId: 'main.client.dart.js',
  clients: {
    _accordion_demo.AccordionDemo: ClientTarget<_accordion_demo.AccordionDemo>(
      'accordion_demo',
    ),
    _calendar_demo.CalendarDemo: ClientTarget<_calendar_demo.CalendarDemo>(
      'calendar_demo',
      params: __calendar_demoCalendarDemo,
    ),
    _carousel_demo.CarouselDemo: ClientTarget<_carousel_demo.CarouselDemo>(
      'carousel_demo',
    ),
    _choice_demo.ChoiceDemo: ClientTarget<_choice_demo.ChoiceDemo>(
      'choice_demo',
    ),
    _color_picker_demo.ColorPickerDemo:
        ClientTarget<_color_picker_demo.ColorPickerDemo>('color_picker_demo'),
    _command_demo.CommandDemo: ClientTarget<_command_demo.CommandDemo>(
      'command_demo',
    ),
    _controls_demo.ControlsDemo: ClientTarget<_controls_demo.ControlsDemo>(
      'controls_demo',
    ),
    _date_input_demo.DateInputDemo:
        ClientTarget<_date_input_demo.DateInputDemo>('date_input_demo'),
    _date_picker_demo.DatePickerDemo:
        ClientTarget<_date_picker_demo.DatePickerDemo>(
          'date_picker_demo',
          params: __date_picker_demoDatePickerDemo,
        ),
    _demo.TabsDemo: ClientTarget<_demo.TabsDemo>('demo'),
    _dialog_demo.DialogDemo: ClientTarget<_dialog_demo.DialogDemo>(
      'dialog_demo',
    ),
    _drawer_demo.DrawerDemo: ClientTarget<_drawer_demo.DrawerDemo>(
      'drawer_demo',
    ),
    _image_cropper_demo.ImageCropperDemo:
        ClientTarget<_image_cropper_demo.ImageCropperDemo>(
          'image_cropper_demo',
        ),
    _input_demo.InputDemo: ClientTarget<_input_demo.InputDemo>('input_demo'),
    _listbox_demo.ListboxDemo: ClientTarget<_listbox_demo.ListboxDemo>(
      'listbox_demo',
    ),
    _menu_demo.MenuDemo: ClientTarget<_menu_demo.MenuDemo>('menu_demo'),
    _pagination_demo.PaginationDemo:
        ClientTarget<_pagination_demo.PaginationDemo>('pagination_demo'),
    _popover_demo.PopoverDemo: ClientTarget<_popover_demo.PopoverDemo>(
      'popover_demo',
    ),
    _primitive_demo.PrimitiveDemo: ClientTarget<_primitive_demo.PrimitiveDemo>(
      'primitive_demo',
    ),
    _resizable_demo.ResizableDemo: ClientTarget<_resizable_demo.ResizableDemo>(
      'resizable_demo',
    ),
    _scroll_area_demo.ScrollAreaDemo:
        ClientTarget<_scroll_area_demo.ScrollAreaDemo>('scroll_area_demo'),
    _select_demo.SelectDemo: ClientTarget<_select_demo.SelectDemo>(
      'select_demo',
    ),
    _slider_demo.SliderDemo: ClientTarget<_slider_demo.SliderDemo>(
      'slider_demo',
    ),
    _suggestions_demo.SuggestionsDemo:
        ClientTarget<_suggestions_demo.SuggestionsDemo>('suggestions_demo'),
    _timeline_demo.TimelineDemo: ClientTarget<_timeline_demo.TimelineDemo>(
      'timeline_demo',
    ),
    _toast_demo.ToastDemo: ClientTarget<_toast_demo.ToastDemo>('toast_demo'),
    _token_input_demo.TokenInputDemo:
        ClientTarget<_token_input_demo.TokenInputDemo>('token_input_demo'),
    _tree_demo.TreeDemo: ClientTarget<_tree_demo.TreeDemo>('tree_demo'),
    _waterfall_demo.WaterfallDemo: ClientTarget<_waterfall_demo.WaterfallDemo>(
      'waterfall_demo',
    ),
  },
);

Map<String, Object?> __calendar_demoCalendarDemo(
  _calendar_demo.CalendarDemo c,
) => {'today': c.today};
Map<String, Object?> __date_picker_demoDatePickerDemo(
  _date_picker_demo.DatePickerDemo c,
) => {'today': c.today};
