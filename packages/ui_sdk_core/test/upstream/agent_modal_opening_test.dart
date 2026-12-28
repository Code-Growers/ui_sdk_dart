import 'package:fake_async/fake_async.dart';
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of upstream agent-modal-opening tests: a modal is open in its state
/// a frame before it's drawn, so a step waits until what it covers is out of
/// reach. A renderer tells the registry through `surroundingOpening`.
void main() {
  ({ObservationRegistry registry, List<int> presses}) mount({
    required bool Function() opening,
    required bool Function() inert,
  }) {
    final registry = ObservationRegistry(), presses = <int>[];
    final binding = ButtonObservationBinding()
      ..surroundingInert = inert
      ..surroundingOpening = opening;
    binding.bind(
      registry,
      label: 'Accept',
      available: () => true,
      press: () {
        presses.add(1);
        return true;
      },
      read: () => const {},
    );
    addTearDown(binding.dispose);
    return (registry: registry, presses: presses);
  }

  test('a step behind a modal that is still opening waits and is covered', () {
    fakeAsync((time) {
      var opening = true;
      final (:registry, :presses) = mount(
        opening: () => opening,
        inert: () => !opening,
      );
      AgentResult? result;
      registry
          .act([AgentStep('Accept', 'press')])
          .then((value) => result = value);
      time.elapse(const Duration(milliseconds: 100));
      expect(result, isNull);
      opening = false;
      time.elapse(const Duration(milliseconds: 100));
      expect(result?.status, AgentStatus.covered);
      expect(presses, isEmpty);
    });
  });

  test('a step the modal does not cover runs once it is drawn', () {
    fakeAsync((time) {
      var opening = true;
      final (:registry, :presses) = mount(
        opening: () => opening,
        inert: () => false,
      );
      AgentResult? result;
      registry
          .act([AgentStep('Accept', 'press')])
          .then((value) => result = value);
      time.elapse(const Duration(milliseconds: 100));
      expect(presses, isEmpty);
      opening = false;
      time.elapse(const Duration(milliseconds: 100));
      expect(result?.status, AgentStatus.completed);
      expect(presses, hasLength(1));
    });
  });

  test('a modal that never shows refuses the step and says so', () {
    fakeAsync((time) {
      final (:registry, :presses) = mount(
        opening: () => true,
        inert: () => false,
      );
      AgentResult? result;
      registry
          .act([AgentStep('Accept', 'press')])
          .then((value) => result = value);
      time.elapse(const Duration(seconds: 6));
      expect(result?.status, AgentStatus.covered);
      expect(result?.message, contains('is not on the page yet'));
      expect(presses, isEmpty);
    });
  });
}
