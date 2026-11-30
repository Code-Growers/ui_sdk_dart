import "image_cropper_demo.dart";
import "color_picker_demo.dart";
import "command_demo.dart";
import "drawer_demo.dart";
import "carousel_demo.dart";
import "menu_demo.dart";
import "token_input_demo.dart";
import "scroll_area_demo.dart";
import "resizable_demo.dart";
import "toast_demo.dart";
import "popover_demo.dart";
import "waterfall_demo.dart";
import "timeline_demo.dart";
import "tree_demo.dart";
import 'input_demo.dart';
import 'primitive_demo.dart';
import 'dialog_demo.dart';
import 'suggestions_demo.dart';
import 'listbox_demo.dart';
import 'date_picker_demo.dart';
import 'date_input_demo.dart';
import 'calendar_demo.dart';
import 'choice_demo.dart';
import 'slider_demo.dart';
import 'accordion_demo.dart';
import 'pagination_demo.dart';
import 'controls_demo.dart';
import 'package:jaspr/server.dart';
import 'package:jaspr/dom.dart';
import 'demo.dart';
import 'select_demo.dart';
import 'main.server.options.dart';

void main() {
  Jaspr.initializeApp(options: defaultServerOptions);
  runApp(
    Document(
      title: 'UI SDK · Primitives',
      head: [
        link(rel: 'icon', href: 'data:,'),
        link(rel: 'stylesheet', href: 'demo.css'),
      ],
      body: main_([
        h1([.text('UI SDK primitives')]),
        h2([.text('Tabs')]),
        const TabsDemo(),
        h2([.text('Select')]),
        const SelectDemo(),
        h2([.text('Listbox')]),
        const ListboxDemo(),
        h2([.text("Tree")]),
        const TreeDemo(),
        h2([.text("Timeline")]),
        const TimelineDemo(),
        h2([.text("Waterfall")]),
        const WaterfallDemo(),
        const SuggestionsDemo(),
        h2([.text('Dialog')]),
        const DialogDemo(),
        h2([.text("Popover")]),
        const PopoverDemo(),
        h2([.text("Toast")]),
        const ToastDemo(),
        h2([.text("Controls")]),
        const ControlsDemo(),
        h2([.text('Field')]),
        const InputDemo(),
        h2([.text('Custom rendering')]),
        const PrimitiveDemo(),
        h2([.text('Pagination')]),
        const PaginationDemo(),
        h2([.text('Accordion')]),
        const AccordionDemo(),
        h2([.text('Slider')]),
        const SliderDemo(),
        h2([.text("Resizable")]),
        const ResizableDemo(),
        h2([.text("Scroll Area")]),
        const ScrollAreaDemo(),
        h2([.text("Token Input")]),
        const TokenInputDemo(),
        h2([.text("Menubar")]),
        const MenuDemo(),
        h2([.text("Carousel")]),
        const CarouselDemo(),
        h2([.text("Drawer")]),
        const DrawerDemo(),
        h2([.text("Command")]),
        const CommandDemo(),
        h2([.text("Color Picker")]),
        const ColorPickerDemo(),
        h2([.text("Image Cropper")]),
        const ImageCropperDemo(),
        const ChoiceDemo(),
        h2([.text('Date Input')]),
        const DateInputDemo(),
        h2([.text('Date Picker')]),
        DatePickerDemo(
          today: DateTime.now().toIso8601String().substring(0, 10),
        ),
        h2([.text('Calendar')]),
        CalendarDemo(today: DateTime.now().toIso8601String().substring(0, 10)),
      ]),
    ),
  );
}
