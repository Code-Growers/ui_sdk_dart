import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream number-input-press.test.ts cases. A key's
/// press on a step button (a click with no pointer) is the step part's
/// `press`; a tap is `pressStart(deferTap: true)` then `pressEnd`.
void main() {
  ({
    PrimitiveInstance<
      SdkNumberInputOptions,
      double?,
      NumberInputApi,
      NumberInputParts
    >
    view,
    List<(double?, NumberInputReason)> commits,
    void Function() passBack,
  })
  mountControlled({double value = 4, bool cancel = false}) {
    final commits = <(double?, NumberInputReason)>[];
    final asked = <double?>[];
    SdkNumberInputOptions options(double? value) =>
        SdkNumberInputOptions.declarative(
          value: value,
          max: 5,
          onValueChange: (change) {
            asked.add(change.value);
            if (cancel) change.cancel();
          },
          onValueCommit: (value, reason) => commits.add((value, reason)),
        );
    final view = numberInputPrimitive.create(options(value));
    addTearDown(view.dispose);
    return (
      view: view,
      commits: commits,
      passBack: () => view.updateOptions(options(asked.last)),
    );
  }

  test('a controlled value commits a key\'s press on a step button before its '
      'owner passes it back', () {
    final (:view, :commits, :passBack) = mountControlled();
    view.parts.increment.resolve(false).press();
    passBack();
    view.parts.decrement.resolve(false).press();
    passBack();
    expect(commits, [
      (5, NumberInputReason.incrementPress),
      (4, NumberInputReason.decrementPress),
    ]);
  });

  test('a controlled value commits a tap on a step button before its owner '
      'passes it back', () {
    final (:view, :commits, :passBack) = mountControlled();
    final increment = view.parts.increment.resolve(false);
    increment.pressStart(deferTap: true);
    increment.pressEnd();
    passBack();
    expect(commits, [(5, NumberInputReason.incrementPress)]);
  });

  test('a press whose step is refused, at a bound or canceled, commits '
      'nothing', () {
    final (:view, :commits, passBack: _) = mountControlled(
      value: 5,
      cancel: true,
    );
    view.parts.increment.resolve(false).press();
    view.parts.decrement.resolve(false).press();
    expect(commits, isEmpty);
  });
}
