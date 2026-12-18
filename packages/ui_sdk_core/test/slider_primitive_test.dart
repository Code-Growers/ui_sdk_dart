import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('an off-center grab can reach both ends of the track', () {
    final instance = sliderPrimitive.create(
      const SdkSliderOptions.declarative(defaultValue: [50]),
    );
    addTearDown(instance.dispose);
    instance.api.bindTravel(
      () => SliderTravel(start: 0, extent: 100, vertical: false, rtl: false),
    );
    final control = instance.parts.control.resolve(null);
    control.press(55, 0, thumb: 0);
    control.move(100, 0);
    expect(instance.api.values, [95]);
    control.move(140, 0);
    expect(instance.api.values, [100]);
    control.release();
    control.press(95, 0, thumb: 0);
    control.move(-40, 0);
    expect(instance.api.values, [0]);
    control.release();
  });

  test('a range slider drags, steps with keys and commits once', () {
    final changes = <List<double>>[], commits = <List<double>>[];
    final events = <NumberFormEvent>[];
    final instance = sliderPrimitive.create(
      SdkSliderOptions.declarative(
        defaultValue: const [20, 60],
        step: 10,
        minStepsBetweenThumbs: 1,
        name: 'price',
        onValueChange: (change) => changes.add(change.value),
        onValueCommit: (change) => commits.add(change.value),
      ),
    );
    addTearDown(instance.dispose);
    final api = instance.api, parts = instance.parts;
    final focused = <int>[];
    api.bindFocusHandler(focused.add);
    api.bindFormEventHandler(events.add);
    // A 100 pixel track that starts at x = 0.
    api.bindTravel(
      () => SliderTravel(start: 0, extent: 100, vertical: false, rtl: false),
    );
    expect(parts.input.resolve(null).value, '20/60');
    expect(parts.thumb.resolve(1).min, 30, reason: 'One step between thumbs.');
    final indicator = parts.indicator.resolve(null);
    expect(indicator.start, 0.2);
    expect(indicator.size, closeTo(0.4, 1e-9));

    // A track press moves the nearest thumb and focuses it.
    final control = parts.control.resolve(null);
    expect(control.press(72, 5), isTrue);
    expect(api.values, [20, 70]);
    expect(focused.last, 1);
    expect(parts.thumb.resolve(1).dragging, isTrue);
    control.move(95, 5);
    control.release();
    expect(api.values, [20, 100]);
    expect(commits, [
      [20, 100],
    ]);
    expect(events, [
      NumberFormEvent.input,
      NumberFormEvent.input,
      NumberFormEvent.change,
    ]);

    // Escape during a drag puts the thumbs back.
    control.press(10, 0);
    expect(api.values, [10, 100]);
    expect(parts.thumb.resolve(0).key('Escape'), isTrue);
    expect(api.values, [20, 100]);
    expect(commits, hasLength(1));

    // Keys step, and the change commits when the keys are released.
    final thumb = parts.thumb.resolve(0);
    expect(thumb.key('ArrowRight'), isTrue);
    expect(thumb.key('PageUp'), isTrue);
    expect(api.values, [90, 100]);
    expect(thumb.key('Tab'), isFalse);
    thumb.keyUp();
    expect(commits.last, [90, 100]);
    expect(parts.thumb.resolve(0).key('ArrowLeft', rtl: true), isTrue);
    expect(api.values, [90, 100], reason: 'The thumbs keep one step apart.');

    parts.thumbInput.resolve(0).adjust(40);
    expect(api.values, [40, 100]);
    expect(commits.last, [40, 100]);
    expect(api.reset(), isTrue);
    expect(api.values, [20, 60]);
    expect(changes.last, [20, 60]);
  });

  test('edge thumb alignment reaches the parts and maps presses', () {
    final instance = sliderPrimitive.create(
      const SdkSliderOptions.declarative(
        thumbAlignment: SliderThumbAlignment.edge,
      ),
    );
    addTearDown(instance.dispose);
    final api = instance.api, parts = instance.parts;
    expect(api.thumbAlignment, SliderThumbAlignment.edge);
    expect(parts.root.resolve(null).thumbAlignment, SliderThumbAlignment.edge);
    expect(parts.thumb.resolve(0).thumbAlignment, SliderThumbAlignment.edge);
    // A 100 pixel track with a 20 pixel thumb: its center travels 10 to 90.
    api.bindTravel(
      () => SliderTravel(
        start: 0,
        extent: 100,
        vertical: false,
        rtl: false,
        thumbExtent: 20,
      ),
    );
    final control = parts.control.resolve(null);
    expect(control.press(90, 5), isTrue);
    control.release();
    expect(api.values, [100]);
    expect(control.press(30, 5), isTrue);
    control.release();
    expect(api.values, [25]);
    final centered = sliderPrimitive.create(
      const SdkSliderOptions.declarative(),
    );
    addTearDown(centered.dispose);
    expect(centered.api.thumbAlignment, SliderThumbAlignment.center);
  });

  test(
    'a controlled vertical slider waits for its owner and agents set it',
    () async {
      final registry = ObservationRegistry();
      final requested = <List<double>>[];
      SdkSliderOptions options(double value, {bool disabled = false}) =>
          SdkSliderOptions.declarative(
            value: [value],
            orientation: SliderOrientation.vertical,
            disabled: disabled,
            format: const NumberInputFormat(style: NumberInputStyle.percent),
            max: 1,
            step: 0.1,
            onValueChange: (change) => requested.add(change.value),
          );
      final instance = sliderPrimitive.create(
        options(0.5),
        observer: registry,
        label: 'Volume',
      );
      addTearDown(instance.dispose);
      final thumb = instance.parts.thumb.resolve(0);
      expect(thumb.valueText, '50%');
      expect(thumb.key('ArrowUp'), isTrue);
      expect(requested.single, [0.6]);
      expect(instance.api.values, [0.5]);
      instance.updateOptions(options(0.6));
      expect(instance.context.state, [0.6]);

      Future<AgentStatus> set(Object? value) async => (await registry.act([
        AgentStep('Volume', 'setValue', [value]),
      ])).status;
      instance.updateOptions(
        const SdkSliderOptions.declarative(defaultValue: [10]),
      );
      expect(await set([30]), AgentStatus.completed);
      expect(instance.api.values, [30]);
      // A single slider takes one number, so two are refused before it runs.
      expect(await set([20, 40]), AgentStatus.invalidArgument);
      instance.updateOptions(
        const SdkSliderOptions.declarative(defaultValue: [10], disabled: true),
      );
      expect(instance.parts.control.resolve(null).press(1, 1), isFalse);
      expect(instance.parts.thumb.resolve(0).key('ArrowRight'), isTrue);
      expect(instance.api.values, [30]);
    },
  );
}
