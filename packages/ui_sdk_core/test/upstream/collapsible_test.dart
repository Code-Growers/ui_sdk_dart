import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream collapsible.test.ts cases. DOM attributes map
/// to the primitive's part states; the renderers translate those to ARIA.
typedef _Collapsible =
    PrimitiveInstance<
      CollapsibleOptions,
      bool,
      CollapsibleApi,
      CollapsibleParts
    >;

_Collapsible _create(CollapsibleOptions options) {
  final instance = collapsiblePrimitive.create(options);
  addTearDown(instance.dispose);
  return instance;
}

void main() {
  group('collapsible', () {
    test('renders closed by default, with the panel out of the page', () {
      final instance = _create(const CollapsibleOptions());
      expect(instance.parts.trigger.resolve(null).open, isFalse);
      expect(
        instance.parts.panel.resolve(const CollapsiblePanelProps()).present,
        isFalse,
      );
    });

    test('open renders the panel and the open attributes', () {
      final instance = _create(const CollapsibleOptions(defaultOpen: true));
      final panel = instance.parts.panel.resolve(const CollapsiblePanelProps());
      expect((panel.present, panel.open), (true, true));
      expect(instance.parts.root.resolve(null).open, isTrue);
      final trigger = instance.parts.trigger.resolve(null);
      expect((trigger.open, trigger.disabled), (true, false));
    });

    test('a kept or findable panel stays in the page, hidden', () {
      final instance = _create(const CollapsibleOptions());
      for (final props in const [
        CollapsiblePanelProps(keepMounted: true),
        CollapsiblePanelProps(hiddenUntilFound: true),
      ]) {
        final panel = instance.parts.panel.resolve(props);
        expect((panel.present, panel.open), (true, false));
      }
    });

    test('toggling calls back with the reason, and can be canceled', () {
      final changes = <CollapsibleChange>[];
      final instance = _create(CollapsibleOptions(onChange: changes.add));
      instance.api.toggle(reason: DisclosureReason.triggerPress);
      expect(changes.single.value, isTrue);
      expect(changes.single.reason, DisclosureReason.triggerPress);
      expect(instance.api.isOpen, isTrue);
      final canceling = _create(
        CollapsibleOptions(onChange: (change) => change.cancel()),
      );
      expect(canceling.api.open(), isFalse);
      expect(canceling.api.isOpen, isFalse);
    });

    test('a controlled collapsible waits for its new value', () {
      final changes = <bool>[];
      void onChange(CollapsibleChange change) => changes.add(change.value);
      final instance = _create(
        CollapsibleOptions(open: false, onChange: onChange),
      );
      instance.api.open();
      expect(changes, [true]);
      expect(instance.api.isOpen, isFalse);
      instance.updateOptions(
        CollapsibleOptions(open: true, onChange: onChange),
      );
      expect(instance.api.isOpen, isTrue);
    });

    test('disabled marks every part and keeps the trigger focusable', () {
      final instance = _create(const CollapsibleOptions(disabled: true));
      expect(instance.parts.trigger.resolve(null).disabled, isTrue);
      expect(instance.parts.root.resolve(null).disabled, isTrue);
      expect(
        instance.parts.panel.resolve(const CollapsiblePanelProps()).disabled,
        isTrue,
      );
      expect(instance.parts.trigger.resolve(null).press(), isFalse);
    });

    test('a controller drives it from anywhere', () {
      final controller = CollapsibleController();
      final instance = _create(CollapsibleOptions(controller: controller));
      instance.updateOptions(CollapsibleOptions(controller: controller));
      controller.open();
      expect(controller.isOpen, isTrue);
      controller.setOpen(false);
      expect(instance.api.isOpen, isFalse);
    });

    test('only the opening find in page caused shows at once', () {
      void onChange(CollapsibleChange _) {}
      CollapsibleOptions options(bool open) =>
          CollapsibleOptions(open: open, onChange: onChange);
      final instance = _create(options(false));
      PanelOpening opening() =>
          instance.parts.panel.resolve(const CollapsiblePanelProps()).opening;
      instance.api.open(reason: DisclosureReason.findInPage);
      instance.updateOptions(options(true));
      expect(opening(), PanelOpening.instant);
      instance.api.settled(true);
      instance.updateOptions(options(false));
      instance.api.settled(false);
      // A parent's own toggle, not a press or find in page.
      instance.updateOptions(options(true));
      expect(opening(), PanelOpening.animate);
    });

    test(
      "a canceled find in page doesn't stop the next opening from animating",
      () {
        void onChange(CollapsibleChange change) {
          if (change.reason == DisclosureReason.findInPage) change.cancel();
        }

        CollapsibleOptions options(bool open) =>
            CollapsibleOptions(open: open, onChange: onChange);
        final instance = _create(options(false));
        expect(instance.api.open(reason: DisclosureReason.findInPage), isFalse);
        instance.updateOptions(options(true));
        expect(
          instance.parts.panel.resolve(const CollapsiblePanelProps()).opening,
          PanelOpening.animate,
        );
      },
    );

    test(
      "a find in page a controlled parent ignores doesn't make its own opening later show at once",
      () async {
        var calls = 0;
        void onChange(CollapsibleChange _) => calls++;
        CollapsibleOptions options(bool open) =>
            CollapsibleOptions(open: open, onChange: onChange);
        final instance = _create(options(false));
        instance.api.open(reason: DisclosureReason.findInPage);
        expect(calls, 1);
        // Upstream advances fake timers by 500 ms; the request window is a
        // real stopwatch of 100 ms here.
        await Future<void>.delayed(const Duration(milliseconds: 150));
        instance.updateOptions(options(true));
        expect(
          instance.parts.panel.resolve(const CollapsiblePanelProps()).opening,
          PanelOpening.animate,
        );
      },
    );

    test('nothing calls back on mount', () {
      final calls = <Object>[];
      _create(
        CollapsibleOptions(
          defaultOpen: true,
          onChange: calls.add,
          onOpenChangeComplete: calls.add,
        ),
      );
      expect(calls, isEmpty);
    });
  });
}
