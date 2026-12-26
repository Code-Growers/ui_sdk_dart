import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('editing axes and primary sliders use the configured color space', () {
    final c = ColorPickerController(
      space: SdkColorSpace.oklch,
      gamut: SdkColorSpace.p3,
      initial: 'oklch(.6 .1 120)',
    );
    expect(c.xAxis, PickerChannel.chroma);
    expect(c.yAxis, PickerChannel.lightness);
    c.area(.25, .3, finish: true);
    expect(c.channelValue(PickerChannel.chroma), closeTo(.1, .00001));
    expect(c.channelValue(PickerChannel.lightness), closeTo(70, .0001));
    expect(c.value, startsWith('oklch('));
    final rgb = ColorPickerController(space: SdkColorSpace.srgb);
    rgb.area(1, 1);
    rgb.channel(PickerChannel.blue, 255);
    expect(rgb.value, 'rgb(255 0 255)');
  });
  test('sRGB gamut output matches the pinned UI SDK across CSS spaces', () {
    const golden = {
      'rebeccapurple': '#663399',
      'hwb(1turn 20% 10% / 25%)': '#e6333340',
      'lab(50% 40 -35)': '#a25cb4',
      'lch(50 80 90deg)': '#8a7600',
      'oklab(70% .15 -.15 / 80%)': '#ce6cf7cc',
      'oklch(60% 0.2 120)': '#758d00',
      'color(display-p3 0 1 0)': '#00fb29',
      'color(srgb-linear .3 .2 .4)': '#957caa',
      'color(xyz-d50 .2 .3 .4)': '#00a8bc',
      'color(xyz-d65 .2 .3 .4)': '#00a7a4',
    };
    for (final entry in golden.entries) {
      final color = SdkColor.parse(entry.key)!;
      expect(color.toGamut().hex, entry.value, reason: entry.key);
    }
  });
  test(
    'missing channels, polar interpolation, contrast and wide gamut serialization',
    () {
      final source = SdkColor.parse('oklch(60% none 20 / .7)')!;
      expect(source.format(), 'oklch(0.6 none 20 / 0.7)');
      final a = SdkColor.parse('hsl(350 100% 50%)')!,
          b = SdkColor.parse('hsl(10 100% 50%)')!;
      expect(a.mix(b, space: SdkColorSpace.hsl).coords[0], 0);
      expect(
        a
            .mix(b, space: SdkColorSpace.hsl, hue: HueInterpolation.longer)
            .coords[0],
        180,
      );
      expect(
        SdkColor.parse('white')!.contrastRatio(SdkColor.parse('black')!),
        closeTo(21, .00001),
      );
      final c = ColorPickerController(
        initial: 'color(display-p3 0 1 0)',
        format: SdkColorSpace.p3,
        gamut: SdkColorSpace.p3,
      );
      expect(c.value, 'color(display-p3 0 1 0)');
      c.channel(PickerChannel.alpha, 50);
      expect(c.value, 'color(display-p3 0 1 0 / 0.5)');
      for (final bad in [
        'rgb(0/1/2)',
        'hsl(.2% 0% 0%)',
        'color(oklab 0 0 0)',
        'rgb(1, none, 2)',
      ]) {
        expect(SdkColor.parse(bad), null);
      }
    },
  );

  test('huge channels parse to colors every space can hold', () {
    for (final text in [
      'color(srgb 1e200 0 0)',
      'color(srgb-linear 1e300 -1e300 1)',
      'color(display-p3 0 1e200 0)',
      'color(xyz 1e308 -1e308 0)',
      'color(xyz-d50 1e308% 1e308% 0)',
      'lab(50 1e300 -1e300)',
      'lch(50 1e300 20)',
      'oklab(0.5 1e300 1e300)',
      'oklch(0.5 1e300 20)',
      'hsl(20 1e300% 1e300%)',
      'hwb(20 1e300% 1e300%)',
    ]) {
      final color = SdkColor.parse(text)!;
      for (final space in SdkColorSpace.values) {
        expect(() => color.convert(space), returnsNormally, reason: text);
      }
      expect(color.toGamut().inGamut(), isTrue, reason: text);
    }
    expect(SdkColor.parse('hsl(1e308turn 50% 50%)'), isNull);
  });

  test('comma colors read long runs of spaces in one pass', () {
    final gap = ' ' * 200000;
    final watch = Stopwatch()..start();
    expect(SdkColor.parse('rgb(1${gap}1,0,0)'), isNull);
    final spaced = SdkColor.parse('rgb(255$gap,${gap}0 , 0)')!;
    expect(spaced.coords, [1, 0, 0]);
    expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
  });

  test('a missing lightness counts as 0', () {
    for (final text in ['oklch(none 0.4 20)', 'oklab(none 0.4 0.4)']) {
      final color = SdkColor.parse(text)!.toGamut();
      expect(color.convert(SdkColorSpace.srgb).coords, [0, 0, 0]);
      expect(PickerColor.parse(text)?.hex, '#000000');
    }
  });
}
