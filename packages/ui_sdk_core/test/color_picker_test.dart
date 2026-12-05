import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test(
    'an echoed color can be vetoed without changing color or committing',
    () {
      late final ColorPickerController c;
      var veto = true;
      final commits = <String>[];
      c = ColorPickerController(
        initial: '#f00',
        controlled: true,
        onChange: (event) {
          c.sync(event.value);
          if (veto) event.cancel();
        },
        onCommit: (color, _) => commits.add(color.hex),
      );
      expect(c.setText('#fff'), false);
      expect(c.value, '#ff0000');
      expect(commits, isEmpty);
      veto = false;
      expect(c.setText('#fff'), true);
      expect(c.value, '#ffffff');
      expect(commits, ['#ffffff']);
    },
  );
  test(
    'supported CSS colors normalize with alpha and hue preserved for gray',
    () {
      expect(PickerColor.parse('hsl(240 100% 50% / 50%)')?.hex, '#0000ff80');
      expect(PickerColor.parse('rgba(100%, 0%, 0%, 0.5)')?.hex, '#ff000080');
      expect(PickerColor.parse('#abc8')?.hex, '#aabbcc88');
      expect(PickerColor.parse('rgb(NaN 0 0)'), null);
      expect(PickerColor.parse('#888', fallbackHue: 230)?.hue, 230);
    },
  );
  test(
    'multiple drag updates commit once and a cancelled swatch cannot change the value',
    () {
      final commits = <String>[];
      final c = ColorPickerController(
        initial: '#f00',
        onChange: (e) {
          if (e.reason == ColorReason.swatch) e.cancel();
        },
        onCommit: (v, _) => commits.add(v.hex),
      );
      c.begin();
      c.area(.5, 0);
      c.area(.5, .5);
      c.commit(ColorReason.drag);
      expect(commits, [c.value]);
      final prior = c.value;
      expect(c.setText('#fff', reason: ColorReason.swatch), false);
      expect(c.value, prior);
    },
  );

  test('describeColor names colors in English', () {
    String name(String css) => describeColor(SdkColor.parse(css)!);
    expect(name('transparent'), 'transparent');
    expect(name('#000'), 'black');
    expect(name('#fff'), 'white');
    expect(name('#808080'), 'gray');
    expect(name('#00f'), 'vivid blue');
    expect(name('#000080'), 'dark blue');
    expect(name('rgb(255 0 0 / 0.5)'), 'vivid red, 50% opaque');
    expect(name('oklch(0.9 0.05 250)'), 'light grayish blue');
    expect(
      ColorPickerController(initial: '#ff0000', gamut: null).label,
      'vivid red',
    );
  });
}
