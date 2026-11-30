// dart format off
// ignore_for_file: type=lint

// GENERATED FILE, DO NOT MODIFY
// Generated with jaspr_builder

import 'package:jaspr/client.dart';

import 'package:tabs_example/accordion_demo.dart' deferred as _accordion_demo;
import 'package:tabs_example/calendar_demo.dart' deferred as _calendar_demo;
import 'package:tabs_example/carousel_demo.dart' deferred as _carousel_demo;
import 'package:tabs_example/choice_demo.dart' deferred as _choice_demo;
import 'package:tabs_example/color_picker_demo.dart'
    deferred as _color_picker_demo;
import 'package:tabs_example/command_demo.dart' deferred as _command_demo;
import 'package:tabs_example/controls_demo.dart' deferred as _controls_demo;
import 'package:tabs_example/date_input_demo.dart' deferred as _date_input_demo;
import 'package:tabs_example/date_picker_demo.dart'
    deferred as _date_picker_demo;
import 'package:tabs_example/demo.dart' deferred as _demo;
import 'package:tabs_example/dialog_demo.dart' deferred as _dialog_demo;
import 'package:tabs_example/drawer_demo.dart' deferred as _drawer_demo;
import 'package:tabs_example/image_cropper_demo.dart'
    deferred as _image_cropper_demo;
import 'package:tabs_example/input_demo.dart' deferred as _input_demo;
import 'package:tabs_example/listbox_demo.dart' deferred as _listbox_demo;
import 'package:tabs_example/menu_demo.dart' deferred as _menu_demo;
import 'package:tabs_example/pagination_demo.dart' deferred as _pagination_demo;
import 'package:tabs_example/popover_demo.dart' deferred as _popover_demo;
import 'package:tabs_example/primitive_demo.dart' deferred as _primitive_demo;
import 'package:tabs_example/resizable_demo.dart' deferred as _resizable_demo;
import 'package:tabs_example/scroll_area_demo.dart'
    deferred as _scroll_area_demo;
import 'package:tabs_example/select_demo.dart' deferred as _select_demo;
import 'package:tabs_example/slider_demo.dart' deferred as _slider_demo;
import 'package:tabs_example/suggestions_demo.dart'
    deferred as _suggestions_demo;
import 'package:tabs_example/timeline_demo.dart' deferred as _timeline_demo;
import 'package:tabs_example/toast_demo.dart' deferred as _toast_demo;
import 'package:tabs_example/token_input_demo.dart'
    deferred as _token_input_demo;
import 'package:tabs_example/tree_demo.dart' deferred as _tree_demo;
import 'package:tabs_example/waterfall_demo.dart' deferred as _waterfall_demo;

/// Default [ClientOptions] for use with your Jaspr project.
///
/// Use this to initialize Jaspr **before** calling [runApp].
///
/// Example:
/// ```dart
/// import 'main.client.options.dart';
///
/// void main() {
///   Jaspr.initializeApp(
///     options: defaultClientOptions,
///   );
///
///   runApp(...);
/// }
/// ```
ClientOptions get defaultClientOptions => ClientOptions(
  clients: {
    'accordion_demo': ClientLoader(
      (p) => _accordion_demo.AccordionDemo(),
      loader: _accordion_demo.loadLibrary,
    ),
    'calendar_demo': ClientLoader(
      (p) => _calendar_demo.CalendarDemo(today: p.get<String>('today')),
      loader: _calendar_demo.loadLibrary,
    ),
    'carousel_demo': ClientLoader(
      (p) => _carousel_demo.CarouselDemo(),
      loader: _carousel_demo.loadLibrary,
    ),
    'choice_demo': ClientLoader(
      (p) => _choice_demo.ChoiceDemo(),
      loader: _choice_demo.loadLibrary,
    ),
    'color_picker_demo': ClientLoader(
      (p) => _color_picker_demo.ColorPickerDemo(),
      loader: _color_picker_demo.loadLibrary,
    ),
    'command_demo': ClientLoader(
      (p) => _command_demo.CommandDemo(),
      loader: _command_demo.loadLibrary,
    ),
    'controls_demo': ClientLoader(
      (p) => _controls_demo.ControlsDemo(),
      loader: _controls_demo.loadLibrary,
    ),
    'date_input_demo': ClientLoader(
      (p) => _date_input_demo.DateInputDemo(),
      loader: _date_input_demo.loadLibrary,
    ),
    'date_picker_demo': ClientLoader(
      (p) => _date_picker_demo.DatePickerDemo(today: p.get<String>('today')),
      loader: _date_picker_demo.loadLibrary,
    ),
    'demo': ClientLoader((p) => _demo.TabsDemo(), loader: _demo.loadLibrary),
    'dialog_demo': ClientLoader(
      (p) => _dialog_demo.DialogDemo(),
      loader: _dialog_demo.loadLibrary,
    ),
    'drawer_demo': ClientLoader(
      (p) => _drawer_demo.DrawerDemo(),
      loader: _drawer_demo.loadLibrary,
    ),
    'image_cropper_demo': ClientLoader(
      (p) => _image_cropper_demo.ImageCropperDemo(),
      loader: _image_cropper_demo.loadLibrary,
    ),
    'input_demo': ClientLoader(
      (p) => _input_demo.InputDemo(),
      loader: _input_demo.loadLibrary,
    ),
    'listbox_demo': ClientLoader(
      (p) => _listbox_demo.ListboxDemo(),
      loader: _listbox_demo.loadLibrary,
    ),
    'menu_demo': ClientLoader(
      (p) => _menu_demo.MenuDemo(),
      loader: _menu_demo.loadLibrary,
    ),
    'pagination_demo': ClientLoader(
      (p) => _pagination_demo.PaginationDemo(),
      loader: _pagination_demo.loadLibrary,
    ),
    'popover_demo': ClientLoader(
      (p) => _popover_demo.PopoverDemo(),
      loader: _popover_demo.loadLibrary,
    ),
    'primitive_demo': ClientLoader(
      (p) => _primitive_demo.PrimitiveDemo(),
      loader: _primitive_demo.loadLibrary,
    ),
    'resizable_demo': ClientLoader(
      (p) => _resizable_demo.ResizableDemo(),
      loader: _resizable_demo.loadLibrary,
    ),
    'scroll_area_demo': ClientLoader(
      (p) => _scroll_area_demo.ScrollAreaDemo(),
      loader: _scroll_area_demo.loadLibrary,
    ),
    'select_demo': ClientLoader(
      (p) => _select_demo.SelectDemo(),
      loader: _select_demo.loadLibrary,
    ),
    'slider_demo': ClientLoader(
      (p) => _slider_demo.SliderDemo(),
      loader: _slider_demo.loadLibrary,
    ),
    'suggestions_demo': ClientLoader(
      (p) => _suggestions_demo.SuggestionsDemo(),
      loader: _suggestions_demo.loadLibrary,
    ),
    'timeline_demo': ClientLoader(
      (p) => _timeline_demo.TimelineDemo(),
      loader: _timeline_demo.loadLibrary,
    ),
    'toast_demo': ClientLoader(
      (p) => _toast_demo.ToastDemo(),
      loader: _toast_demo.loadLibrary,
    ),
    'token_input_demo': ClientLoader(
      (p) => _token_input_demo.TokenInputDemo(),
      loader: _token_input_demo.loadLibrary,
    ),
    'tree_demo': ClientLoader(
      (p) => _tree_demo.TreeDemo(),
      loader: _tree_demo.loadLibrary,
    ),
    'waterfall_demo': ClientLoader(
      (p) => _waterfall_demo.WaterfallDemo(),
      loader: _waterfall_demo.loadLibrary,
    ),
  },
);
