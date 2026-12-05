import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream popup-presets.test.ts cases: what each preset
/// gives a popup an app writes with [popupPrimitive]. The browser's popover
/// style reset is a renderer concern, so those cases check the preset's flag.
void main() {
  Future<void> settle() => Future<void>.delayed(Duration.zero);
  const trigger = PopupTriggerProps('rename', label: 'Rename');

  PrimitiveInstance<SdkPopupOptions, PopupState, PopupApi, PopupParts> mount(
    PopupPreset preset, [
    SdkPopupOptions options = const SdkPopupOptions(id: 'p'),
  ]) {
    final view = popupPrimitive('own', preset).create(options);
    addTearDown(view.dispose);
    return view;
  }

  // Opened from its trigger, so it knows the trigger that opened it.
  PrimitiveInstance<SdkPopupOptions, PopupState, PopupApi, PopupParts> opened(
    PopupPreset preset, [
    SdkPopupOptions options = const SdkPopupOptions(id: 'p'),
  ]) {
    final view = mount(preset, options);
    if (preset.press) {
      view.parts.trigger.resolve(trigger).press();
    } else {
      view.api.setOpen(true);
    }
    return view;
  }

  PopupState asSheet(PopupPreset preset) => opened(
    preset,
    const SdkPopupOptions(id: 'p', presentation: PopupPresentation.sheet),
  ).context.state;

  group('popoverPreset', () {
    test(
      'opens on a press as a non-modal dialog named by its trigger',
      () async {
        final view = mount(popoverPreset);
        view.parts.trigger.resolve(trigger).press();
        await settle();
        expect(view.context.state.open, isTrue);
        final content = view.parts.content.resolve(null);
        expect(content.role, PopupRole.dialog);
        expect(content.labelledBy, 'rename');
        expect(content.label, isNull);
        expect(content.ariaModal, isFalse);
      },
    );

    test('is placed beside its trigger', () {
      expect(opened(popoverPreset).parts.content.resolve(null).placed, isTrue);
    });

    test("undoes the browser's popover styles", () {
      expect(popoverPreset.resetStyles, isTrue);
    });
  });

  for (final (name, preset) in [
    ('selectPreset', selectPreset),
    ('comboboxPreset', comboboxPreset),
    ('datePickerPreset', datePickerPreset),
    ('menuPreset', menuPreset),
  ]) {
    test("$name keeps the browser's popover styles", () {
      expect(preset.resetStyles, isFalse);
    });
  }

  group('dialogPreset', () {
    test('names and marks an untitled dialog the way Dialog does', () async {
      final view = mount(dialogPreset);
      view.parts.trigger.resolve(trigger).press();
      await settle();
      final content = view.parts.content.resolve(null);
      expect(content.role, PopupRole.dialog);
      expect(content.labelledBy, isNull);
      expect(content.label, 'Rename');
      expect(content.ariaModal, isTrue);
    });

    test('a title names it', () async {
      final view = opened(dialogPreset);
      view.mountPart('title').update(const {}, const {}, const {});
      await settle();
      final content = view.parts.content.resolve(null);
      expect(content.labelledBy, view.parts.title.resolve(null).id);
      expect(content.label, isNull);
    });

    test(
      "one that only traps focus isn't marked modal, since the page stays usable",
      () {
        final view = opened(
          dialogPreset,
          const SdkPopupOptions(id: 'p', modal: PopupModal.trapFocus),
        );
        expect(view.context.state.modal, PopupModal.trapFocus);
        expect(view.parts.content.resolve(null).ariaModal, isFalse);
      },
    );

    test("refuses dismissals while it isn't dismissible", () {
      final view = opened(
        dialogPreset,
        const SdkPopupOptions(id: 'p', dismissible: false),
      );
      view.parts.content.resolve(null).escape();
      expect(view.context.state.open, isTrue);
      view.api.close();
      expect(view.context.state.open, isFalse);
    });

    test('presents as a sheet', () {
      final state = asSheet(dialogPreset);
      expect(state.presentation, 'sheet');
    });
  });

  group('alertDialogPreset', () {
    test(
      'is an alert dialog named after its trigger, and leaves modal to its primitive',
      () async {
        final view = opened(alertDialogPreset);
        await settle();
        expect(view.context.state.modal, PopupModal.nonmodal);
        final content = view.parts.content.resolve(null);
        expect(content.role, PopupRole.alertdialog);
        expect(content.labelledBy, isNull);
        expect(content.label, 'Rename');
        expect(content.ariaModal, isFalse);
      },
    );

    test('never presents as a sheet', () {
      final view = opened(
        alertDialogPreset,
        const SdkPopupOptions(id: 'p', presentation: PopupPresentation.sheet),
      );
      expect(view.context.state.presentation, 'popover');
      expect(view.parts.content.resolve(null).presentation, isNull);
    });
  });

  test(
    'drawerPreset leaves modal to its primitive and is named after its trigger',
    () {
      final view = opened(drawerPreset);
      expect(view.context.state.modal, PopupModal.nonmodal);
      expect(view.parts.content.resolve(null).label, 'Rename');
    },
  );

  group('menuPreset', () {
    test('is a menu that Tab closes, and keeps modal to its primitive', () {
      final reasons = <PopupReason>[];
      final view = opened(
        menuPreset,
        SdkPopupOptions(
          id: 'p',
          onOpenChange: (change) => reasons.add(change.reason),
        ),
      );
      expect(view.parts.content.resolve(null).role, PopupRole.menu);
      expect(view.context.state.modal, PopupModal.nonmodal);
      view.parts.content.resolve(null).tabOut();
      expect(view.context.state.open, isFalse);
      expect(reasons.last, PopupReason.focusOut);
    });

    test("hands the content a controller's payload", () {
      final view = mount(menuPreset);
      view.api.open(payload: {'row': 3});
      expect(view.context.state.payload, {'row': 3});
    });

    test('presents as a sheet', () {
      expect(asSheet(menuPreset).presentation, 'sheet');
    });
  });

  group('selectPreset', () {
    test('is modal to the pointer, and Tab closes it', () {
      final view = opened(selectPreset);
      expect(view.context.state.modal, PopupModal.pointer);
      view.parts.content.resolve(null).tabOut();
      expect(view.context.state.open, isFalse);
    });

    test('is modal as a sheet', () {
      final state = asSheet(selectPreset);
      expect(state.presentation, 'sheet');
      expect(state.modal, PopupModal.modal);
    });
  });

  test("comboboxPreset isn't modal, and leaves Tab to the browser", () {
    final view = opened(comboboxPreset);
    expect(view.context.state.modal, PopupModal.nonmodal);
    view.parts.content.resolve(null).tabOut();
    expect(view.context.state.open, isTrue);
  });

  group('datePickerPreset', () {
    test('is never modal, even as a sheet', () {
      final state = asSheet(datePickerPreset);
      expect(state.presentation, 'sheet');
      expect(state.modal, PopupModal.nonmodal);
    });

    test(
      "leaves opening to its component, so a trigger press doesn't open it",
      () {
        final view = mount(datePickerPreset);
        view.parts.trigger.resolve(trigger).press();
        expect(view.context.state.open, isFalse);
      },
    );
  });

  test(
    'triggerMenuPreset never presents as a sheet, and leaves Tab to the browser',
    () {
      final view = opened(
        triggerMenuPreset,
        const SdkPopupOptions(id: 'p', presentation: PopupPresentation.sheet),
      );
      expect(view.context.state.presentation, 'popover');
      view.parts.content.resolve(null).tabOut();
      expect(view.context.state.open, isTrue);
    },
  );
}
