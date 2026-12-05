import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of upstream popup.test.ts cases that sat under grouped parity rows.
/// Upstream `createPopupLayer` without a DOM maps onto the core controllers'
/// presence (the trigger only points at a mounted popup), and
/// `resolveBehavior(kind, options)` onto [popupPrimitive] with a preset and
/// the options passed beside it.
void main() {
  test('presence follows open, and nothing touches a document', () {
    // Core is DOM-free: presence is the popup's own state.
    final c = DialogController<void, void>();
    expect(c.triggerState('t').controls, isFalse);
    c.open();
    expect(c.isOpen, isTrue);
    expect(c.triggerState('t').controls, isTrue);
    c.close();
    c.syncTriggerPresentation(modal: false);
    expect(c.isOpen, isFalse);
    expect(c.triggerState('t').controls, isFalse);
  });

  test(
    'each kind of popup starts from its preset, and options passed beside it win',
    () {
      PrimitiveInstance<SdkPopupOptions, PopupState, PopupApi, PopupParts>
      opened(PopupPreset preset, [PopupModal? modal]) {
        final view = popupPrimitive(
          'own',
          preset,
        ).create(SdkPopupOptions(id: 'p', modal: modal));
        addTearDown(view.dispose);
        view.api.setOpen(true);
        return view;
      }

      // A menu: Tab closes it.
      final menu = opened(menuPreset);
      menu.parts.content.resolve(null).tabOut();
      expect(menu.context.state.open, isFalse);
      // A popover: not modal, and Tab leaves it open.
      final pop = opened(popoverPreset);
      expect(pop.context.state.modal, PopupModal.nonmodal);
      pop.parts.content.resolve(null).tabOut();
      expect(pop.context.state.open, isTrue);
      // A dialog: modal, and marked so.
      final dialog = opened(dialogPreset);
      expect(dialog.context.state.modal, PopupModal.modal);
      expect(dialog.parts.content.resolve(null).ariaModal, isTrue);
      // An option passed beside the preset wins; one left out keeps it.
      expect(
        opened(dialogPreset, PopupModal.nonmodal).context.state.modal,
        PopupModal.nonmodal,
      );
      expect(
        opened(popoverPreset, PopupModal.modal).context.state.modal,
        PopupModal.modal,
      );
      expect(opened(dialogPreset, null).context.state.modal, PopupModal.modal);
    },
  );
}
