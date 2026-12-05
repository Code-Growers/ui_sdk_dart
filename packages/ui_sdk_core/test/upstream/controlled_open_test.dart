import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream controlled-open.test.ts cases. Mounting the
/// content is the renderers' job; the core half is that a popup controlled
/// open from its first render is open before anything happens.
void main() {
  const options = [SelectOption('a', 'A')];
  final popups = <String, bool Function()>{
    'autocomplete': () =>
        AutocompleteController(options, controlledOpen: true).isOpen,
    'combobox': () => ComboboxController(options, controlledOpen: true).isOpen,
    'alert dialog': () =>
        DialogController<void, void>(alert: true, controlledOpen: true).isOpen,
    'dialog': () => DialogController<void, void>(controlledOpen: true).isOpen,
    'drawer': () => DrawerController<void, void>(controlledOpen: true).isOpen,
    'hover card': () => HoverCardController<void>(controlledOpen: true).isOpen,
    'menu': () => SdkMenuController(const [
      MenuEntry('a', 'A'),
    ], controlledOpen: true).open,
    'popover': () => PopoverController<void, void>(controlledOpen: true).isOpen,
    'select': () => SelectController(options, controlledOpen: true).isOpen,
    'tooltip': () => TooltipController<void>(
      controlledOpen: true,
      group: TooltipGroup(),
    ).isOpen,
  };
  for (final MapEntry(key: name, value: open) in popups.entries) {
    test('$name open from its first render mounts its content', () {
      expect(open(), isTrue);
    });
  }

  test('a primitive open from its first render resolves open content', () {
    final dialog = dialogPrimitive.create(
      const SdkDialogOptions.declarative(id: 'd', open: true),
    );
    addTearDown(dialog.dispose);
    expect(dialog.parts.content.resolve(null).open, isTrue);
    final popover = popoverPrimitive.create(
      const SdkPopoverOptions.declarative(id: 'p', open: true),
    );
    addTearDown(popover.dispose);
    expect(popover.parts.content.resolve(null).open, isTrue);
  });
}
