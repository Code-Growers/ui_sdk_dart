// Ports upstream packages/core/test/unchanged-render.test.ts: a render that
// changes nothing, with callbacks written inline (new functions each render),
// tells no subscriber.
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

typedef _Case = ({
  String name,
  PrimitiveInstance<dynamic, dynamic, dynamic, dynamic> Function() create,
  Object? Function() options,
  void Function(dynamic parts) read,
});

_Case _case<O, S, A, P>(
  String name,
  PrimitiveDefinition<O, S, A, P> definition,
  O Function() options,
  void Function(P parts) read,
) => (
  name: name,
  create: () => definition.create(options()),
  options: options,
  read: (parts) => read(parts as P),
);

void _ignore([Object? _, Object? _]) {}

final _cases = <_Case>[
  _case(
    'accordion',
    accordionPrimitive,
    () => AccordionOptions.declarative(onValueChange: _ignore),
    (p) {
      p.root.resolve(null);
      p.item.resolve('a');
    },
  ),
  _case(
    'autocomplete',
    autocompletePrimitive,
    () => SdkAutocompleteOptions.declarative(
      id: 'a',
      items: const [],
      onValueChange: _ignore,
    ),
    (p) => p.input.resolve(null),
  ),
  _case(
    'avatar',
    avatarPrimitive,
    () => SdkAvatarOptions(onLoadingStatusChange: _ignore),
    (p) => p.root.resolve(null),
  ),
  _case(
    'button',
    buttonPrimitive,
    () => SdkButtonOptions(action: () {}),
    (p) => p.root.resolve(null),
  ),
  _case(
    'calendar',
    calendarPrimitive,
    () => SdkCalendarOptions.declarative(onValueChange: _ignore),
    (p) => p.root.resolve(null),
  ),
  _case(
    'carousel',
    carouselPrimitive,
    () => SdkCarouselOptions.declarative(id: 'c', onPageChange: _ignore),
    (p) {
      p.root.resolve(null);
      p.viewport.resolve(null);
    },
  ),
  _case(
    'checkbox',
    checkboxPrimitive,
    () => SdkCheckboxOptions.declarative(onCheckedChange: _ignore),
    (p) {
      p.root.resolve(null);
      p.input.resolve(null);
    },
  ),
  _case(
    'checkbox group',
    checkboxGroupPrimitive,
    () => SdkCheckboxGroupOptions.declarative(onValueChange: _ignore),
    (p) => p.group.resolve(null),
  ),
  _case(
    'collapsible',
    collapsiblePrimitive,
    () => CollapsibleOptions(onChange: _ignore),
    (p) {
      p.root.resolve(null);
      p.trigger.resolve(null);
    },
  ),
  _case(
    'combobox',
    comboboxPrimitive,
    () => SdkComboboxOptions.declarative(
      id: 'c',
      items: const [],
      onValueChange: _ignore,
    ),
    (p) => p.root.resolve(null),
  ),
  _case(
    'command',
    commandPrimitive,
    () => SdkCommandOptions.declarative(id: 'k', items: const []),
    (p) => p.input.resolve(null),
  ),
  _case(
    'date picker',
    datePickerPrimitive,
    () => SdkDatePickerOptions.declarative(id: 'd', onValueChange: _ignore),
    (p) => p.trigger.resolve(null),
  ),
  _case(
    'alert dialog',
    alertDialogPrimitive,
    () => SdkDialogOptions.declarative(id: 'a', onOpenChange: _ignore),
    (p) => p.content.resolve(null),
  ),
  _case(
    'dialog',
    dialogPrimitive,
    () => SdkDialogOptions.declarative(id: 'd', onOpenChange: _ignore),
    (p) => p.content.resolve(null),
  ),
  _case(
    'drawer',
    drawerPrimitive,
    () => SdkDrawerOptions.declarative(id: 'd', onOpenChange: _ignore),
    (p) => p.content.resolve(null),
  ),
  _case('field', fieldPrimitive, () => const SdkFieldOptions(id: 'f'), (p) {
    p.root.resolve(null);
    p.control.resolve(null);
  }),
  _case(
    'file input',
    fileInputPrimitive,
    () => SdkFileInputOptions<String>.declarative(
      id: 'u',
      onValueChange: _ignore,
    ),
    (p) => p.root.resolve(null),
  ),
  _case(
    'hover card',
    hoverCardPrimitive,
    () => SdkPopoverOptions.declarative(id: 'h', onOpenChange: _ignore),
    (p) => p.content.resolve(null),
  ),
  _case(
    'input',
    inputPrimitive,
    () => SdkInputOptions.declarative(onValueChange: _ignore),
    (p) => p.root.resolve(null),
  ),
  _case(
    'textarea',
    textareaPrimitive,
    () => SdkInputOptions.declarative(onValueChange: _ignore),
    (p) => p.root.resolve(null),
  ),
  _case(
    'listbox',
    listboxPrimitive,
    () => SdkListboxOptions.declarative(onValueChange: _ignore),
    (p) => p.root.resolve(null),
  ),
  _case(
    'menu',
    menuPrimitive,
    () =>
        SdkMenuOptions.declarative(id: 'm', items: const [], onAction: _ignore),
    (p) => p.content.resolve(null),
  ),
  _case(
    'menubar',
    menubarPrimitive,
    () => SdkMenubarOptions.declarative(id: 'b', entries: const []),
    (p) => p.root.resolve(null),
  ),
  _case(
    'meter',
    meterPrimitive,
    () => const GaugeOptions(kind: GaugeKind.meter, value: 20),
    (p) => p.part.resolve(GaugePart.root),
  ),
  _case(
    'navigation menu',
    navigationMenuPrimitive,
    () => SdkNavigationMenuOptions.declarative(
      id: 'n',
      items: const [],
      onValueChange: _ignore,
    ),
    (p) {
      p.root.resolve(null);
      p.list.resolve(null);
    },
  ),
  _case(
    'number input',
    numberInputPrimitive,
    () => SdkNumberInputOptions.declarative(onValueChange: _ignore),
    (p) {
      p.root.resolve(null);
      p.control.resolve(null);
    },
  ),
  _case(
    'otp input',
    otpInputPrimitive,
    () => SdkOtpInputOptions.declarative(maxLength: 4, onValueChange: _ignore),
    (p) => p.root.resolve(null),
  ),
  _case(
    'pagination',
    paginationPrimitive,
    () => SdkPaginationOptions.declarative(onPageChange: _ignore),
    (p) => p.root.resolve(null),
  ),
  _case(
    'password input',
    passwordInputPrimitive,
    () => SdkInputOptions.declarative(onValueChange: _ignore),
    (p) => p.control.resolve(null),
  ),
  _case(
    'popover',
    popoverPrimitive,
    () => SdkPopoverOptions.declarative(id: 'p', onOpenChange: _ignore),
    (p) => p.content.resolve(null),
  ),
  _case(
    'progress',
    progressPrimitive,
    () => const GaugeOptions(kind: GaugeKind.progress, value: 20),
    (p) => p.part.resolve(GaugePart.root),
  ),
  _case(
    'radio group',
    radioGroupPrimitive,
    () => SdkRadioGroupOptions.declarative(onValueChange: _ignore),
    (p) => p.group.resolve(null),
  ),
  _case(
    'resizable',
    resizablePrimitive,
    () => SdkResizableOptions.declarative(onLayoutChange: _ignore),
    (p) => p.root.resolve(null),
  ),
  _case(
    'scroll area',
    scrollAreaPrimitive,
    () => const SdkScrollAreaOptions(),
    (p) {
      p.root.resolve(null);
      p.viewport.resolve(null);
    },
  ),
  _case(
    'select',
    selectPrimitive,
    () => SdkSelectOptions.declarative(
      id: 's',
      items: const [],
      onValueChange: _ignore,
    ),
    (p) {
      p.root.resolve(null);
      p.trigger.resolve(null);
    },
  ),
  _case(
    'separator',
    separatorPrimitive,
    () => (orientation: SeparatorOrientation.horizontal, decorative: false),
    (p) => p.root.resolve(null),
  ),
  _case(
    'slider',
    sliderPrimitive,
    () => SdkSliderOptions.declarative(
      defaultValue: const [20],
      onValueChange: _ignore,
      onValueCommit: _ignore,
    ),
    (p) {
      p.root.resolve(null);
      p.thumb.resolve(0);
    },
  ),
  _case(
    'switch',
    switchPrimitive,
    () => SdkSwitchOptions.declarative(onCheckedChange: _ignore),
    (p) {
      p.root.resolve(null);
      p.thumb.resolve(null);
    },
  ),
  _case(
    'toast region',
    toastRegionPrimitive,
    () => SdkToastRegionOptions(toaster: _toaster),
    (p) => p.region.resolve(null),
  ),
  _case(
    'token input',
    tokenInputPrimitive,
    () => SdkTokenInputOptions.declarative(id: 't', onValueChange: _ignore),
    (p) => p.root.resolve(null),
  ),
  _case(
    'tabs',
    tabsPrimitive,
    () => SdkTabsOptions.declarative(
      id: 't',
      defaultValue: 'a',
      onValueChange: _ignore,
    ),
    (p) {
      p.root.resolve(null);
      p.list.resolve(null);
      p.tab.resolve('a');
    },
  ),
  _case(
    'toggle',
    togglePrimitive,
    () => ToggleOptions(onChange: _ignore),
    (p) => p.root.resolve(null),
  ),
  _case(
    'toggle group',
    toggleGroupPrimitive,
    () => ToggleGroupOptions.declarative(onValueChange: _ignore),
    (p) => p.group.resolve(null),
  ),
  _case(
    'toolbar',
    toolbarPrimitive,
    () => const SdkToolbarOptions.declarative(),
    (p) {
      p.root.resolve(null);
      p.button.resolve('a');
    },
  ),
  _case(
    'tooltip',
    tooltipPrimitive,
    () => SdkPopoverOptions.declarative(id: 't', onOpenChange: _ignore),
    (p) => p.content.resolve(null),
  ),
  _case(
    'tree',
    treePrimitive,
    () => SdkTreeOptions.declarative(
      id: 't',
      items: const [],
      onValueChange: _ignore,
    ),
    (p) => p.root.resolve(null),
  ),
];

final _toaster = Toaster();

void main() {
  for (final entry in _cases) {
    group(entry.name, () {
      test('does nothing when rendered again unchanged', () {
        final instance = entry.create();
        addTearDown(instance.dispose);
        entry.read(instance.parts);
        var told = 0;
        instance.context.addListener(() => told++);
        for (var render = 0; render < 3; render++) {
          // Each render hands over equal options with new inline callbacks,
          // then reads the parts the way a renderer does.
          (instance as dynamic).updateOptions(entry.options());
          entry.read(instance.parts);
        }
        expect(told, 0);
      });
    });
  }

  test('an option that changes what a read part shows still tells', () {
    final instance = tabsPrimitive.create(
      SdkTabsOptions.declarative(id: 't', defaultValue: 'a'),
    );
    addTearDown(instance.dispose);
    instance.parts.list.resolve(null);
    var told = 0;
    instance.context.addListener(() => told++);
    instance.updateOptions(
      SdkTabsOptions.declarative(
        id: 't',
        defaultValue: 'a',
        orientation: TabsOrientation.vertical,
      ),
    );
    expect(told, 1);
  });
}
