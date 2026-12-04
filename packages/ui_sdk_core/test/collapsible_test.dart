import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test(
    'controlled request waits for owner, veto and controller replacement are respected',
    () {
      final first = CollapsibleController(), second = CollapsibleController();
      final requests = <bool>[];
      final instance = collapsiblePrimitive.create(
        CollapsibleOptions(
          controller: first,
          open: false,
          onChange: (event) => requests.add(event.value),
        ),
      );
      expect(first.open(), true);
      expect(first.isOpen, false);
      expect(requests, [true]);
      instance.updateOptions(
        CollapsibleOptions(
          controller: second,
          open: true,
          onChange: (event) => event.cancel(),
        ),
      );
      expect(first.close(), false);
      expect(second.isOpen, true);
      expect(second.close(), false);
      instance.dispose();
      expect(second.open(), false);
    },
  );

  test(
    'change details preserve controller events, cancellation, and source',
    () {
      final controller = CollapsibleController();
      final changes = <CollapsibleChange>[];
      final event = Object();
      final instance = collapsiblePrimitive.create(
        CollapsibleOptions(
          controller: controller,
          onChange: (change) {
            expect(change.source, currentChangeSource);
            changes.add(change);
            if (!change.value) change.cancel();
          },
        ),
      );
      addTearDown(instance.dispose);
      withChangeSource(ChangeSource.keyboard, () {
        expect(
          controller.open(reason: DisclosureReason.triggerPress, event: event),
          isTrue,
        );
        expect(controller.close(event: event), isFalse);
      });
      withChangeSource(ChangeSource.agent, () => controller.toggle());
      expect(changes.map((c) => c.source), [
        ChangeSource.keyboard,
        ChangeSource.programmatic,
        ChangeSource.agent,
      ]);
      expect(changes.map((c) => c.event), [event, event, null]);
      expect(controller.isOpen, isTrue);
    },
  );

  test('custom slots keep the closing panel present until exit completes', () {
    final completions = <bool>[];
    final reasons = <DisclosureReason>[];
    final controller = CollapsibleController();
    final instance = collapsiblePrimitive.create(
      CollapsibleOptions(
        controller: controller,
        onChange: (change) => reasons.add(change.reason),
        onOpenChangeComplete: completions.add,
      ),
    );
    addTearDown(instance.dispose);
    CollapsibleTrigger trigger() => instance.parts.trigger.resolve(null);
    CollapsiblePanel panel([
      CollapsiblePanelProps props = const CollapsiblePanelProps(),
    ]) => instance.parts.panel.resolve(props);
    expect(trigger().panelPresent, isFalse);
    expect(panel().present, isFalse);
    expect(
      panel(const CollapsiblePanelProps(keepMounted: true)).present,
      isTrue,
    );
    expect(
      panel(const CollapsiblePanelProps(hiddenUntilFound: true)).present,
      isTrue,
    );
    expect(trigger().press(), isTrue);
    expect(panel().opening, PanelOpening.animate);
    final detach = instance.api.registerPanel();
    instance.api.settled(true);
    expect(panel().opening, PanelOpening.mount);
    expect(controller.close(), isTrue);
    expect(panel().exiting, isTrue);
    expect(panel().present, isTrue);
    expect(trigger().panelPresent, isTrue);
    instance.api.settled(
      true,
    ); // A superseded opening cannot complete the close.
    expect(completions, [true]);
    instance.api.exited();
    expect(panel().present, isFalse);
    expect(trigger().panelPresent, isTrue);
    detach();
    detach();
    expect(trigger().panelPresent, isFalse);
    instance.api.settled(false);
    expect(completions, [true, false]);
    expect(reasons, [
      DisclosureReason.triggerPress,
      DisclosureReason.imperative,
    ]);
  });

  test(
    'only an accepted recent search request opens a controlled panel instantly',
    () async {
      bool veto = true;
      final reasons = <DisclosureReason>[];
      CollapsibleOptions options(bool open) => CollapsibleOptions(
        open: open,
        disabled: true,
        onChange: (change) {
          reasons.add(change.reason);
          if (veto) change.cancel();
        },
      );
      final instance = collapsiblePrimitive.create(options(false));
      addTearDown(instance.dispose);
      CollapsiblePanel panel() =>
          instance.parts.panel.resolve(const CollapsiblePanelProps());
      expect(instance.parts.trigger.resolve(null).press(), isFalse);
      expect(panel().reveal(), isFalse);
      instance.updateOptions(options(true));
      expect(panel().opening, PanelOpening.animate);
      instance.updateOptions(options(false));
      veto = false;
      expect(panel().reveal(), isTrue);
      expect(panel().open, isFalse);
      instance.updateOptions(options(true));
      expect(panel().opening, PanelOpening.instant);
      instance.updateOptions(options(false));
      expect(panel().reveal(), isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 150));
      instance.updateOptions(options(true));
      expect(panel().opening, PanelOpening.animate);
      expect(reasons, List.filled(3, DisclosureReason.findInPage));
    },
  );
}
