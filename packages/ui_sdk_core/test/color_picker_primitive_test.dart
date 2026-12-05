import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('a color picker drags, steps, types and picks swatches', () {
    final commits = <String>[];
    final instance = colorPickerPrimitive.create(
      SdkColorPickerOptions.declarative(
        id: 'tint',
        name: 'tint',
        defaultValue: '#ff0000',
        swatches: const ['#00ff00', '#0000ff'],
        onValueCommit: (color, _) => commits.add(color.hex),
      ),
    );
    addTearDown(instance.dispose);
    final parts = instance.parts;
    expect(instance.context.state, '#ff0000');
    final area = parts.area.resolve(null);
    expect(area.x, closeTo(1, 1e-9));
    expect(area.y, closeTo(0, 1e-9));
    expect(area.drag(0, 0), isTrue);
    area.release();
    expect(instance.context.state, '#ffffff');
    expect(commits, hasLength(1));

    expect(parts.input.resolve(null).commit('#336699'), isTrue);
    expect(instance.context.state, '#336699');
    final hue = parts.slider.resolve(null);
    expect(hue.channel, PickerChannel.hue);
    expect(hue.key('Home'), isTrue);
    expect(parts.slider.resolve(null).value, 0);

    expect(parts.swatchItem.resolve('#0000ff').press(), isTrue);
    expect(instance.context.state, '#0000ff');
    expect(parts.swatchItem.resolve('#0000ff').selected, isTrue);
    expect(parts.hiddenInput.resolve(null).value, '#0000ff');
    instance.api.reset();
    expect(instance.context.state, '#ff0000');
    final agent = colorPickerPrimitive.agentActions!(
      instance.context.options,
      instance.api,
    );
    expect(agent['setValue']!(['#123456']), isTrue);
    expect(instance.context.state, '#123456');
  });
}
