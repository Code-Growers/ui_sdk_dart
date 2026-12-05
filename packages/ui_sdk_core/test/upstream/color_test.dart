import 'dart:math' as math;

import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream color.test.ts cases onto [SdkColor].
void main() {
  SdkColor color(String text) {
    final parsed = SdkColor.parse(text);
    if (parsed == null) throw ArgumentError("$text isn't a color");
    return parsed;
  }

  List<double?> coordsOf(String text, SdkColorSpace space) =>
      color(text).convert(space).coords;

  void expectCoords(
    List<double?> coords,
    List<double?> expected, [
    int digits = 4,
  ]) {
    for (var i = 0; i < 3; i++) {
      if (expected[i] == null) {
        expect(coords[i], isNull, reason: 'channel $i');
      } else {
        // vitest's toBeCloseTo(x, digits) checks |a - b| < 10^-digits / 2.
        expect(
          coords[i],
          closeTo(expected[i]!, math.pow(10, -digits) / 2),
          reason: 'channel $i',
        );
      }
    }
  }

  void expectColor(
    SdkColor c,
    SdkColorSpace space,
    List<double?> coords, [
    double alpha = 1,
  ]) {
    expect(c.space, space);
    expect(c.coords, coords);
    expect(c.alpha, alpha);
  }

  group('parsing', () {
    test('reads hex in every length', () {
      expectColor(color('#f00'), SdkColorSpace.srgb, [1, 0, 0]);
      expect(color('#ff000080').alpha, closeTo(.502, .0005));
      expect(color('#F0F8').coords, [1, 0, 1]);
      expect(SdkColor.parse('#12'), isNull);
    });

    test('reads named colors and transparent, in any case', () {
      expectColor(color('RebeccaPurple'), SdkColorSpace.srgb, [.4, .2, .6]);
      expectColor(color('transparent'), SdkColorSpace.srgb, [0, 0, 0], 0);
      expect(SdkColor.parse('currentcolor'), isNull);
      expect(SdkColor.parse('constructor'), isNull);
    });

    test('reads modern and legacy rgb() and hsl()', () {
      expectColor(color('rgb(255 0 0 / 50%)'), SdkColorSpace.srgb, [
        1,
        0,
        0,
      ], .5);
      expectColor(color('rgba(255, 0, 0, 0.5)'), SdkColorSpace.srgb, [
        1,
        0,
        0,
      ], .5);
      expect(color('rgb(100% 50% 0%)').coords, [1, .5, 0]);
      expectColor(color('hsl(120deg 50% 25%)'), SdkColorSpace.hsl, [
        120,
        50,
        25,
      ]);
      expect(color('hsla(0.5turn, 50%, 25%, 1)').coords, [180, 50, 25]);
    });

    test('keeps the space a color is written in', () {
      expect(color('hwb(200 10% 20%)').space, SdkColorSpace.hwb);
      expectColor(color('lab(50% 50% -50%)'), SdkColorSpace.lab, [
        50,
        62.5,
        -62.5,
      ]);
      expect(color('oklch(70% 50% 2rad)').coords[0], .7);
      expect(color('oklch(70% 50% 2rad)').coords[1], .2);
      expect(color('color(display-p3 1 0 0)').space, SdkColorSpace.p3);
      expect(color('color(xyz 0.5 0.5 0.5)').space, SdkColorSpace.xyzD65);
    });

    test('reads none as a missing channel', () {
      expect(color('oklch(0.7 0.1 none)').coords, [.7, .1, null]);
      expect(SdkColor.parse('rgb(none, 0, 0)'), isNull);
    });

    test('clamps where CSS clamps', () {
      expectColor(color('rgb(300 -20 0 / 2)'), SdkColorSpace.srgb, [1, 0, 0]);
      expect(color('oklch(1.5 -0.1 0)').coords, [1, 0, 0]);
      expect(color('color(display-p3 1.2 0 0)').coords[0], 1.2);
    });

    test("returns null for text that isn't a color", () {
      for (final text in [
        '',
        'red blue',
        'rgb(1 2)',
        'hsl(10% 50% 50%)',
        'lab(50 1deg 0)',
        'oklch(0.5 0.1 1 / 1 / 1)',
      ]) {
        expect(SdkColor.parse(text), isNull, reason: text);
      }
    });

    test('rejects a long number with a bad suffix in linear time', () {
      final watch = Stopwatch()..start();
      expect(SdkColor.parse('rgb(${'1' * 50000}x 0 0)'), isNull);
      expect(watch.elapsedMilliseconds, lessThan(100));
    });
  });

  group('converting', () {
    test('matches CSS Color 4 for sRGB red', () {
      expectCoords(coordsOf('red', SdkColorSpace.oklab), [
        .62796,
        .22486,
        .12585,
      ]);
      expectCoords(coordsOf('red', SdkColorSpace.oklch), [
        .62796,
        .25768,
        29.2339,
      ], 3);
      expectCoords(coordsOf('red', SdkColorSpace.lab), [
        54.2905,
        80.8049,
        69.891,
      ], 3);
      expectCoords(coordsOf('red', SdkColorSpace.lch), [
        54.2905,
        106.8372,
        40.8577,
      ], 3);
      expectCoords(coordsOf('red', SdkColorSpace.p3), [.91749, .20029, .13856]);
      expectCoords(coordsOf('red', SdkColorSpace.xyzD65), [
        .41239,
        .21264,
        .01933,
      ]);
    });

    test('goes through HSL, HSV and HWB', () {
      expectCoords(coordsOf('#7654cd', SdkColorSpace.hsl), [
        256.8595,
        54.7511,
        56.6667,
      ]);
      expectCoords(coordsOf('#7654cd', SdkColorSpace.hsv), [
        256.8595,
        59.0244,
        80.3922,
      ]);
      expectCoords(coordsOf('#7654cd', SdkColorSpace.hwb), [
        256.8595,
        32.9412,
        19.6078,
      ]);
      expect(
        color(
          'hwb(256.8595 32.9412% 19.6078%)',
        ).convert(SdkColorSpace.srgb).hex,
        '#7654cd',
      );
    });

    test('round-trips through every space', () {
      const spaces = [
        SdkColorSpace.linearSrgb,
        SdkColorSpace.p3,
        SdkColorSpace.hsl,
        SdkColorSpace.hsv,
        SdkColorSpace.hwb,
        SdkColorSpace.lab,
        SdkColorSpace.lch,
        SdkColorSpace.oklab,
        SdkColorSpace.oklch,
        SdkColorSpace.xyzD50,
      ];
      final start = color('#7654cd');
      for (final space in spaces) {
        expectCoords(
          start.convert(space).convert(SdkColorSpace.srgb).coords,
          start.coords,
          6,
        );
      }
    });

    test('keeps an out-of-gamut color through HSL', () {
      final light = SdkColor(SdkColorSpace.srgb, [1.2, 1.1, 1]);
      expectCoords(
        light.convert(SdkColorSpace.hsl).convert(SdkColorSpace.srgb).coords,
        light.coords,
        6,
      );
    });

    test('marks the hue of a grey as missing', () {
      expect(coordsOf('white', SdkColorSpace.oklch)[2], isNull);
      expect(coordsOf('#808080', SdkColorSpace.hsl)[0], isNull);
      expect(coordsOf('black', SdkColorSpace.lch)[2], isNull);
    });

    test('counts a missing channel as 0', () {
      expectCoords(
        coordsOf('oklch(0.7 none 120)', SdkColorSpace.srgb),
        coordsOf('oklch(0.7 0 0)', SdkColorSpace.srgb),
      );
    });

    test('returns the color itself in its own space, and keeps its alpha', () {
      final red = color('rgb(255 0 0 / 0.5)');
      expect(red.convert(SdkColorSpace.srgb), same(red));
      expect(red.convert(SdkColorSpace.oklch).alpha, .5);
    });
  });

  group('formatting', () {
    test('writes each space in its CSS syntax', () {
      final red = color('red');
      expect(red.format(), 'rgb(255 0 0)');
      expect(red.hex, '#ff0000');
      expect(red.format(SdkColorSpace.hsl), 'hsl(0 100% 50%)');
      expect(red.format(SdkColorSpace.oklch), 'oklch(0.628 0.2577 29.23)');
      expect(red.format(SdkColorSpace.lab), 'lab(54.29 80.8 69.89)');
      expect(
        red.format(SdkColorSpace.p3),
        'color(display-p3 0.9175 0.2003 0.1386)',
      );
    });

    test('writes alpha after a slash, and in hex as a fourth byte', () {
      expect(color('rgb(255 0 0 / 0.5)').format(), 'rgb(255 0 0 / 0.5)');
      expect(color('rgb(0 0 0 / 0.5)').hex, '#00000080');
    });

    test('rounds to the precision', () {
      expect(
        color('red').format(SdkColorSpace.oklch, 3),
        'oklch(0.63 0.26 29)',
      );
      expect(color('oklch(0.5 0 none)').format(), 'oklch(0.5 0 none)');
    });

    test('writes HSV as HSL', () {
      expect(
        color('hsl(120 50% 50%)').convert(SdkColorSpace.hsv).format(),
        'hsl(120 50% 50%)',
      );
    });

    test('writes a hue lost in conversion as 0', () {
      expect(color('white').format(SdkColorSpace.oklch), 'oklch(1 0 0)');
    });

    test('clips a wide color to fit an sRGB format', () {
      expect(color('color(display-p3 1 0 0)').hex, '#ff0000');
    });
  });

  group('gamut', () {
    test('says which screens can show a color', () {
      expect(color('red').inGamut(), isTrue);
      expect(color('color(display-p3 1 0 0)').inGamut(), isFalse);
      expect(
        color('color(display-p3 1 0 0)').inGamut(SdkColorSpace.p3),
        isTrue,
      );
      expect(color('oklch(0.7 0.4 150)').inGamut(SdkColorSpace.p3), isFalse);
    });

    test('maps a color into the gamut, keeping its lightness and hue', () {
      final wide = color('oklch(0.7 0.4 150)');
      for (final gamut in [SdkColorSpace.srgb, SdkColorSpace.p3]) {
        final mapped = wide.toGamut(gamut);
        expect(mapped.space, SdkColorSpace.oklch);
        expect(mapped.inGamut(gamut), isTrue);
        expect(mapped.coords[0], closeTo(.7, .05));
        expect((mapped.coords[2]! - 150).abs(), lessThan(5));
        expect(mapped.coords[1], lessThan(.3));
      }
    });

    test('leaves a color that fits as it is', () {
      final red = color('red');
      expect(red.toGamut(), same(red));
    });

    test('maps colors past white and black to them', () {
      expect(color('oklch(1.2 0.2 30)').toGamut().hex, '#ffffff');
      expect(color('lab(0 40 40)').toGamut().hex, '#000000');
    });
  });

  group('comparing', () {
    test('gives the WCAG 2 contrast ratio', () {
      expect(color('black').contrastRatio(color('white')), closeTo(21, 5e-6));
      expect(color('white').contrastRatio(color('black')), closeTo(21, 5e-6));
      expect(color('#777').contrastRatio(color('#fff')), closeTo(4.48, .005));
      expect(color('red').contrastRatio(color('red')), 1);
    });

    test('measures how different two colors look in Oklab', () {
      expect(color('red').distance(color('red')), 0);
      expect(color('red').distance(color('#fe0000')), lessThan(.02));
      expect(color('black').distance(color('white')), closeTo(1, 5e-6));
    });
  });

  group('mixing', () {
    test('mixes halfway in Oklab by default, like color-mix()', () {
      final mixed = color('white').mix(color('black'));
      expect(mixed.space, SdkColorSpace.oklab);
      expectCoords(mixed.coords, [.5, 0, 0]);
      expect(
        color(
          'red',
        ).mix(color('blue'), amount: .25, space: SdkColorSpace.srgb).format(),
        'rgb(191.25 0 63.75)',
      );
    });

    test(
      'takes the shorter way around the hue wheel, or the one asked for',
      () {
        final red = color('hsl(350 100% 50%)'),
            orange = color('hsl(30 100% 50%)');
        double hue(
          SdkColor a,
          SdkColor b, [
          HueInterpolation h = HueInterpolation.shorter,
        ]) => a.mix(b, space: SdkColorSpace.hsl, hue: h).coords[0]!;
        expect(hue(red, orange), closeTo(10, .005));
        expect(hue(red, orange, HueInterpolation.longer), closeTo(190, .005));
        expect(
          hue(orange, red, HueInterpolation.increasing),
          closeTo(190, .005),
        );
        expect(
          hue(orange, red, HueInterpolation.decreasing),
          closeTo(10, .005),
        );
      },
    );

    test(
      "mixes premultiplied by alpha, and a missing channel takes the other's",
      () {
        final mixed = color(
          'rgb(255 0 0 / 0)',
        ).mix(color('rgb(0 0 255)'), space: SdkColorSpace.srgb);
        expect(mixed.alpha, .5);
        expectCoords(mixed.coords, [0, 0, 1]);
        expectCoords(
          color(
            'oklch(0.6 0 none)',
          ).mix(color('oklch(0.8 0.2 120)'), space: SdkColorSpace.oklch).coords,
          [.7, .1, 120],
        );
      },
    );
  });
}
