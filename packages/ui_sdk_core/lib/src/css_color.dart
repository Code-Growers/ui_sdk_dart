import 'dart:math' as math;

// Conversion matrices and CSS names from the pinned UI SDK color foundation.
const _linearSrgbToXyz = <List<double>>[
  [506752 / 1228815, 87881 / 245763, 12673 / 70218],
  [87098 / 409605, 175762 / 245763, 12673 / 175545],
  [7918 / 409605, 87881 / 737289, 1001167 / 1053270],
];
const _xyzToLinearSrgb = <List<double>>[
  [12831 / 3959, -329 / 214, -1974 / 3959],
  [-851781 / 878810, 1648619 / 878810, 36519 / 878810],
  [705 / 12673, -2585 / 12673, 705 / 667],
];
const _linearP3ToXyz = <List<double>>[
  [608311 / 1250200, 189793 / 714400, 198249 / 1000160],
  [35783 / 156275, 247089 / 357200, 198249 / 2500400],
  [0, 32229 / 714400, 5220557 / 5000800],
];
const _xyzToLinearP3 = <List<double>>[
  [446124 / 178915, -333277 / 357830, -72051 / 178915],
  [-14852 / 17905, 63121 / 35810, 423 / 17905],
  [11844 / 330415, -50337 / 660830, 316169 / 330415],
];
const _d65ToD50 = <List<double>>[
  [1.0479297925449969, 0.022946870601609652, -0.05019226628920524],
  [0.02962780877005599, 0.9904344267538799, -0.017073799063418826],
  [-0.009243040646204504, 0.015055191490298152, 0.7518742814281371],
];
const _d50ToD65 = <List<double>>[
  [0.955473421488075, -0.02309845494876471, 0.06325924320057072],
  [-0.0283697093338637, 1.0099953980813041, 0.021041441191917323],
  [0.012314014864481998, -0.020507649298898964, 1.330365926242124],
];
const _xyzToLms = <List<double>>[
  [0.819022437996703, 0.3619062600528904, -0.1288737815209879],
  [0.0329836539323885, 0.9292868615863434, 0.0361446663506424],
  [0.0481771893596242, 0.2642395317527308, 0.6335478284694309],
];
const _lmsToOklab = <List<double>>[
  [0.210454268309314, 0.7936177747023054, -0.0040720430116193],
  [1.9779985324311684, -2.42859224204858, 0.450593709617411],
  [0.0259040424655478, 0.7827717124575296, -0.8086757548750474],
];
const _oklabToLms = <List<double>>[
  [1, 0.3963377773761749, 0.2158037573099136],
  [1, -0.1055613458156586, -0.0638541728258133],
  [1, -0.0894841775298119, -1.2914855480194092],
];
const _lmsToXyz = <List<double>>[
  [1.2268798758459243, -0.5578149944602171, 0.2813910456659647],
  [-0.0405757452148008, 1.112286803280317, -0.0717110580655164],
  [-0.0763729366746601, -0.4214933324022432, 1.5869240198367816],
];
const _names = <String, String>{
  'aliceblue': '#f0f8ff',
  'antiquewhite': '#faebd7',
  'aqua': '#00ffff',
  'aquamarine': '#7fffd4',
  'azure': '#f0ffff',
  'beige': '#f5f5dc',
  'bisque': '#ffe4c4',
  'black': '#000000',
  'blanchedalmond': '#ffebcd',
  'blue': '#0000ff',
  'blueviolet': '#8a2be2',
  'brown': '#a52a2a',
  'burlywood': '#deb887',
  'cadetblue': '#5f9ea0',
  'chartreuse': '#7fff00',
  'chocolate': '#d2691e',
  'coral': '#ff7f50',
  'cornflowerblue': '#6495ed',
  'cornsilk': '#fff8dc',
  'crimson': '#dc143c',
  'cyan': '#00ffff',
  'darkblue': '#00008b',
  'darkcyan': '#008b8b',
  'darkgoldenrod': '#b8860b',
  'darkgray': '#a9a9a9',
  'darkgreen': '#006400',
  'darkgrey': '#a9a9a9',
  'darkkhaki': '#bdb76b',
  'darkmagenta': '#8b008b',
  'darkolivegreen': '#556b2f',
  'darkorange': '#ff8c00',
  'darkorchid': '#9932cc',
  'darkred': '#8b0000',
  'darksalmon': '#e9967a',
  'darkseagreen': '#8fbc8f',
  'darkslateblue': '#483d8b',
  'darkslategray': '#2f4f4f',
  'darkslategrey': '#2f4f4f',
  'darkturquoise': '#00ced1',
  'darkviolet': '#9400d3',
  'deeppink': '#ff1493',
  'deepskyblue': '#00bfff',
  'dimgray': '#696969',
  'dimgrey': '#696969',
  'dodgerblue': '#1e90ff',
  'firebrick': '#b22222',
  'floralwhite': '#fffaf0',
  'forestgreen': '#228b22',
  'fuchsia': '#ff00ff',
  'gainsboro': '#dcdcdc',
  'ghostwhite': '#f8f8ff',
  'gold': '#ffd700',
  'goldenrod': '#daa520',
  'gray': '#808080',
  'green': '#008000',
  'greenyellow': '#adff2f',
  'grey': '#808080',
  'honeydew': '#f0fff0',
  'hotpink': '#ff69b4',
  'indianred': '#cd5c5c',
  'indigo': '#4b0082',
  'ivory': '#fffff0',
  'khaki': '#f0e68c',
  'lavender': '#e6e6fa',
  'lavenderblush': '#fff0f5',
  'lawngreen': '#7cfc00',
  'lemonchiffon': '#fffacd',
  'lightblue': '#add8e6',
  'lightcoral': '#f08080',
  'lightcyan': '#e0ffff',
  'lightgoldenrodyellow': '#fafad2',
  'lightgray': '#d3d3d3',
  'lightgreen': '#90ee90',
  'lightgrey': '#d3d3d3',
  'lightpink': '#ffb6c1',
  'lightsalmon': '#ffa07a',
  'lightseagreen': '#20b2aa',
  'lightskyblue': '#87cefa',
  'lightslategray': '#778899',
  'lightslategrey': '#778899',
  'lightsteelblue': '#b0c4de',
  'lightyellow': '#ffffe0',
  'lime': '#00ff00',
  'limegreen': '#32cd32',
  'linen': '#faf0e6',
  'magenta': '#ff00ff',
  'maroon': '#800000',
  'mediumaquamarine': '#66cdaa',
  'mediumblue': '#0000cd',
  'mediumorchid': '#ba55d3',
  'mediumpurple': '#9370db',
  'mediumseagreen': '#3cb371',
  'mediumslateblue': '#7b68ee',
  'mediumspringgreen': '#00fa9a',
  'mediumturquoise': '#48d1cc',
  'mediumvioletred': '#c71585',
  'midnightblue': '#191970',
  'mintcream': '#f5fffa',
  'mistyrose': '#ffe4e1',
  'moccasin': '#ffe4b5',
  'navajowhite': '#ffdead',
  'navy': '#000080',
  'oldlace': '#fdf5e6',
  'olive': '#808000',
  'olivedrab': '#6b8e23',
  'orange': '#ffa500',
  'orangered': '#ff4500',
  'orchid': '#da70d6',
  'palegoldenrod': '#eee8aa',
  'palegreen': '#98fb98',
  'paleturquoise': '#afeeee',
  'palevioletred': '#db7093',
  'papayawhip': '#ffefd5',
  'peachpuff': '#ffdab9',
  'peru': '#cd853f',
  'pink': '#ffc0cb',
  'plum': '#dda0dd',
  'powderblue': '#b0e0e6',
  'purple': '#800080',
  'rebeccapurple': '#663399',
  'red': '#ff0000',
  'rosybrown': '#bc8f8f',
  'royalblue': '#4169e1',
  'saddlebrown': '#8b4513',
  'salmon': '#fa8072',
  'sandybrown': '#f4a460',
  'seagreen': '#2e8b57',
  'seashell': '#fff5ee',
  'sienna': '#a0522d',
  'silver': '#c0c0c0',
  'skyblue': '#87ceeb',
  'slateblue': '#6a5acd',
  'slategray': '#708090',
  'slategrey': '#708090',
  'snow': '#fffafa',
  'springgreen': '#00ff7f',
  'steelblue': '#4682b4',
  'tan': '#d2b48c',
  'teal': '#008080',
  'thistle': '#d8bfd8',
  'tomato': '#ff6347',
  'turquoise': '#40e0d0',
  'violet': '#ee82ee',
  'wheat': '#f5deb3',
  'white': '#ffffff',
  'whitesmoke': '#f5f5f5',
  'yellow': '#ffff00',
  'yellowgreen': '#9acd32',
  'transparent': '#0000',
};

enum SdkColorSpace {
  srgb('srgb'),
  linearSrgb('srgb-linear'),
  p3('display-p3'),
  hsl('hsl'),
  hsv('hsv'),
  hwb('hwb'),
  lab('lab'),
  lch('lch'),
  oklab('oklab'),
  oklch('oklch'),
  xyzD65('xyz-d65'),
  xyzD50('xyz-d50');

  const SdkColorSpace(this.css);
  final String css;
}

typedef _Channels = List<double>;
_Channels _multiply(List<List<double>> matrix, _Channels v) => [
  for (final row in matrix) row[0] * v[0] + row[1] * v[1] + row[2] * v[2],
];
double _linear(double v) => v.abs() <= .04045
    ? v / 12.92
    : v.sign * math.pow((v.abs() + .055) / 1.055, 2.4);
double _gamma(double v) => v.abs() <= .0031308
    ? 12.92 * v
    : v.sign * (1.055 * math.pow(v.abs(), 1 / 2.4) - .055);
double _cube(double x) => x * x * x;
double _root(double x) => x.sign * math.pow(x.abs(), 1 / 3);
const _white = [.3457 / .3585, 1.0, (1 - .3457 - .3585) / .3585];
const _epsilon = 216 / 24389, _kappa = 24389 / 27;

_Channels _toRgb(SdkColorSpace space, _Channels v) {
  final h = v[0], s = v[1] / 100, l = v[2] / 100;
  if (space == SdkColorSpace.hwb) {
    final total = s + l;
    if (total >= 1) return List.filled(3, s / total);
    return _toRgb(SdkColorSpace.hsv, [
      h,
      100,
      100,
    ]).map((x) => x * (1 - total) + s).toList();
  }
  double channel(double n) {
    if (space == SdkColorSpace.hsl) {
      final k = (n + h / 30) % 12;
      return l -
          s *
              math.min(l, 1 - l) *
              math.max(-1, math.min(1, math.min(k - 3, 9 - k)));
    }
    final k = (n + h / 60) % 6;
    return l - l * s * math.max(0, math.min(1, math.min(k, 4 - k)));
  }

  return (space == SdkColorSpace.hsl ? [0.0, 8.0, 4.0] : [5.0, 3.0, 1.0])
      .map(channel)
      .toList();
}

_Channels _fromRgb(SdkColorSpace space, _Channels v) {
  final r = v[0],
      g = v[1],
      b = v[2],
      hi = v.reduce(math.max),
      lo = v.reduce(math.min),
      d = hi - lo;
  final h = d < 1e-10
      ? double.nan
      : 60 *
            (hi == r
                ? (g - b) / d
                : hi == g
                ? (b - r) / d + 2
                : (r - g) / d + 4) %
            360;
  if (space == SdkColorSpace.hwb) return [h, 100 * lo, 100 * (1 - hi)];
  if (space == SdkColorSpace.hsv) {
    return [h, h.isNaN || hi == 0 ? 0 : 100 * d / hi, 100 * hi];
  }
  final l = (hi + lo) / 2,
      s = h.isNaN || l == 0 || l == 1 ? 0.0 : (hi - l) / math.min(l, 1 - l);
  return [s < 0 ? (h + 180) % 360 : h, 100 * s.abs(), 100 * l];
}

_Channels _cartesian(_Channels v) {
  final angle = (v[2].isNaN ? 0 : v[2]) * math.pi / 180;
  return [v[0], v[1] * math.cos(angle), v[1] * math.sin(angle)];
}

_Channels _polar(_Channels v, double threshold) {
  final c = math.sqrt(v[1] * v[1] + v[2] * v[2]);
  return [
    v[0],
    c,
    c < threshold ? double.nan : (math.atan2(v[2], v[1]) * 180 / math.pi) % 360,
  ];
}

_Channels _toXyz(SdkColorSpace space, _Channels v) {
  switch (space) {
    case SdkColorSpace.xyzD65:
      return v;
    case SdkColorSpace.xyzD50:
      return _multiply(_d50ToD65, v);
    case SdkColorSpace.linearSrgb:
      return _multiply(_linearSrgbToXyz, v);
    case SdkColorSpace.srgb:
      return _toXyz(SdkColorSpace.linearSrgb, v.map(_linear).toList());
    case SdkColorSpace.p3:
      return _multiply(_linearP3ToXyz, v.map(_linear).toList());
    case SdkColorSpace.oklab:
      return _multiply(
        _lmsToXyz,
        _multiply(_oklabToLms, v).map(_cube).toList(),
      );
    case SdkColorSpace.oklch:
      return _toXyz(SdkColorSpace.oklab, _cartesian(v));
    case SdkColorSpace.lch:
      return _toXyz(SdkColorSpace.lab, _cartesian(v));
    case SdkColorSpace.lab:
      final y = (v[0] + 16) / 116;
      final axes = [y + v[1] / 500, y, y - v[2] / 200];
      return _toXyz(SdkColorSpace.xyzD50, [
        for (final (i, n) in axes.indexed)
          _white[i] *
              (_cube(n) > _epsilon ? _cube(n) : (116 * n - 16) / _kappa),
      ]);
    default:
      return _toXyz(SdkColorSpace.srgb, _toRgb(space, v));
  }
}

const _rgbFamily = {
  SdkColorSpace.srgb,
  SdkColorSpace.hsl,
  SdkColorSpace.hsv,
  SdkColorSpace.hwb,
};

// Upstream's conversion graph within the sRGB family: HSL and HSV hang off
// sRGB and HWB off HSV, so these conversions never pass through XYZ.
double _familyHue(_Channels rgb, double max, double delta) {
  if (delta < 1e-7) return double.nan;
  final [r, g, b] = rgb;
  final hue = max == r
      ? 60 * ((g - b) / delta + (g < b ? 6 : 0))
      : max == g
      ? 60 * ((b - r) / delta + 2)
      : 60 * ((r - g) / delta + 4);
  return ((hue % 360) + 360) % 360;
}

_Channels _srgbToHsv(_Channels rgb) {
  final max = rgb.reduce(math.max), delta = max - rgb.reduce(math.min);
  final hue = _familyHue(rgb, max, delta);
  return [hue, hue.isNaN || max == 0 ? 0 : delta / max * 100, max * 100];
}

_Channels _hsvToSrgb(_Channels v) {
  final s = v[1] / 100, value = v[2] / 100;
  double channel(double n) {
    final k = (n + v[0] / 60) % 6;
    return value - value * s * math.max(0, math.min(math.min(k, 4 - k), 1));
  }

  return [channel(5), channel(3), channel(1)];
}

_Channels _hwbToHsv(_Channels v) {
  final total = v[1] + v[2];
  if (total >= 100) return [v[0], 0, v[1] / total * 100];
  final value = 100 - v[2];
  return [v[0], value == 0 ? 0 : (1 - v[1] / value) * 100, value];
}

_Channels _hsvToHwb(_Channels v) => [
  v[0],
  (100 - v[1]) * (v[2] / 100),
  100 - v[2],
];

_Channels _srgbToHsl(_Channels rgb) {
  final max = rgb.reduce(math.max), min = rgb.reduce(math.min);
  final l = (max + min) / 2;
  var hue = _familyHue(rgb, max, max - min);
  var s = hue.isNaN || l == 0 || l == 1 ? 0.0 : (max - l) / math.min(l, 1 - l);
  if (s < 0) {
    hue += 180;
    s = -s;
  }
  return [((hue % 360) + 360) % 360, s * 100, l * 100];
}

_Channels _hslToSrgb(_Channels v) {
  final s = v[1] / 100, l = v[2] / 100;
  double channel(double n) {
    final k = (n + v[0] / 30) % 12;
    return l -
        s *
            math.min(l, 1 - l) *
            math.max(-1, math.min(math.min(k - 3, 9 - k), 1));
  }

  return [channel(0), channel(8), channel(4)];
}

_Channels _familyConvert(SdkColorSpace from, SdkColorSpace to, _Channels v) {
  if (from == SdkColorSpace.hwb && to == SdkColorSpace.hsv) {
    return _hwbToHsv(v);
  }
  if (from == SdkColorSpace.hsv && to == SdkColorSpace.hwb) {
    return _hsvToHwb(v);
  }
  final rgb = switch (from) {
    SdkColorSpace.hsl => _hslToSrgb(v),
    SdkColorSpace.hsv => _hsvToSrgb(v),
    SdkColorSpace.hwb => _hsvToSrgb(_hwbToHsv(v)),
    _ => v,
  };
  return switch (to) {
    SdkColorSpace.hsl => _srgbToHsl(rgb),
    SdkColorSpace.hsv => _srgbToHsv(rgb),
    SdkColorSpace.hwb => _hsvToHwb(_srgbToHsv(rgb)),
    _ => rgb,
  };
}

_Channels _fromXyz(SdkColorSpace space, _Channels v) {
  switch (space) {
    case SdkColorSpace.xyzD65:
      return v;
    case SdkColorSpace.xyzD50:
      return _multiply(_d65ToD50, v);
    case SdkColorSpace.linearSrgb:
      return _multiply(_xyzToLinearSrgb, v);
    case SdkColorSpace.srgb:
      return _multiply(_xyzToLinearSrgb, v).map(_gamma).toList();
    case SdkColorSpace.p3:
      return _multiply(_xyzToLinearP3, v).map(_gamma).toList();
    case SdkColorSpace.oklab:
      return _multiply(
        _lmsToOklab,
        _multiply(_xyzToLms, v).map(_root).toList(),
      );
    case SdkColorSpace.oklch:
      return _polar(_fromXyz(SdkColorSpace.oklab, v), .000004);
    case SdkColorSpace.lch:
      return _polar(_fromXyz(SdkColorSpace.lab, v), .02);
    case SdkColorSpace.lab:
      final xyz = _multiply(_d65ToD50, v);
      final axes = [
        for (final (i, n) in xyz.indexed)
          n / _white[i] > _epsilon
              ? _root(n / _white[i])
              : (_kappa * n / _white[i] + 16) / 116,
      ];
      return [
        116 * axes[1] - 16,
        500 * (axes[0] - axes[1]),
        200 * (axes[1] - axes[2]),
      ];
    default:
      return _fromRgb(space, _fromXyz(SdkColorSpace.srgb, v));
  }
}

/// CSS Color 4 coordinates. Missing channels survive storage in their original
/// space. Conversion uses zero for a missing coordinate and preserves opacity.
class SdkColor {
  SdkColor(this.space, Iterable<double?> coords, [double opacity = 1])
    : coords = List.unmodifiable(coords),
      alpha = opacity.clamp(0, 1) {
    if (this.coords.length != 3 ||
        !opacity.isFinite ||
        this.coords.any((v) => v != null && !v.isFinite)) {
      throw ArgumentError('Expected three finite or missing color channels.');
    }
  }
  final SdkColorSpace space;
  final List<double?> coords;
  final double alpha;
  _Channels get _numbers => coords.map((v) => v ?? 0.0).toList();
  SdkColor convert(SdkColorSpace target) {
    if (target == space) return this;
    // The sRGB family converts within itself, as upstream's conversion graph
    // does, so no round trip through XYZ adds drift (red keeps hue 0).
    final result = _rgbFamily.contains(space) && _rgbFamily.contains(target)
        ? _familyConvert(space, target, _numbers)
        : _fromXyz(target, _toXyz(space, _numbers));
    return SdkColor(target, result.map((n) => n.isNaN ? null : n), alpha);
  }

  bool inGamut([SdkColorSpace gamut = SdkColorSpace.srgb]) {
    if (gamut != SdkColorSpace.srgb && gamut != SdkColorSpace.p3) {
      throw ArgumentError.value(gamut);
    }
    return convert(gamut)._numbers.every((x) => x >= -.000075 && x <= 1.000075);
  }

  double distance(SdkColor other) {
    final a = convert(SdkColorSpace.oklab)._numbers,
        b = other.convert(SdkColorSpace.oklab)._numbers;
    return math.sqrt(
      List.generate(3, (i) => math.pow(a[i] - b[i], 2)).reduce((x, y) => x + y),
    );
  }

  SdkColor toGamut([SdkColorSpace gamut = SdkColorSpace.srgb]) {
    if (inGamut(gamut)) return this;
    final polar = convert(SdkColorSpace.oklch), l = polar.coords[0] ?? 0;
    if (l >= 1 || l <= 0) {
      return SdkColor(
        gamut,
        List.filled(3, l >= 1 ? 1.0 : 0.0),
        alpha,
      ).convert(space);
    }
    SdkColor clip(SdkColor c) => SdkColor(
      gamut,
      c.convert(gamut)._numbers.map((x) => x.clamp(0, 1)),
      alpha,
    );
    var clipped = clip(this);
    if (clipped.distance(this) < .02) return clipped.convert(space);
    var low = 0.0, high = polar.coords[1] ?? 0.0, inside = true;
    while (high - low > .0001) {
      final mid = (high + low) / 2,
          probe = SdkColor(SdkColorSpace.oklch, [
            l,
            mid,
            polar.coords[2],
          ], alpha);
      if (inside && probe.inGamut(gamut)) {
        low = mid;
        continue;
      }
      clipped = clip(probe);
      final delta = clipped.distance(probe);
      if (delta >= .02) {
        high = mid;
      } else if (.02 - delta < .0001) {
        break;
      } else {
        inside = false;
        low = mid;
      }
    }
    return clipped.convert(space);
  }

  double contrastRatio(SdkColor other) {
    double luminance(SdkColor c) =>
        math.max(0, c.convert(SdkColorSpace.xyzD65)._numbers[1]);
    final a = luminance(this), b = luminance(other);
    return (math.max(a, b) + .05) / (math.min(a, b) + .05);
  }

  SdkColor mix(
    SdkColor other, {
    double amount = .5,
    SdkColorSpace space = SdkColorSpace.oklab,
    HueInterpolation hue = HueInterpolation.shorter,
  }) {
    final a = convert(space), b = other.convert(space), w = amount.clamp(0, 1);
    final alpha = a.alpha + (b.alpha - a.alpha) * w;
    final index = _hueIndex(space);
    double? blend(int i) {
      final x = a.coords[i], y = b.coords[i];
      if (x == null && y == null) return null;
      var from = x ?? y!, to = y ?? x!;
      if (i == index) {
        from %= 360;
        to %= 360;
        final d = to - from;
        if (hue == HueInterpolation.shorter && d > 180 ||
            hue == HueInterpolation.longer && d > 0 && d < 180 ||
            hue == HueInterpolation.decreasing && d > 0) {
          from += 360;
        }
        if (hue == HueInterpolation.shorter && d < -180 ||
            hue == HueInterpolation.longer && d > -180 && d <= 0 ||
            hue == HueInterpolation.increasing && d < 0) {
          to += 360;
        }
        return (from + (to - from) * w) % 360;
      }
      return alpha == 0
          ? from + (to - from) * w
          : (from * a.alpha * (1 - w) + to * b.alpha * w) / alpha;
    }

    return SdkColor(space, List.generate(3, blend), alpha);
  }

  String get hex {
    final rgb = convert(SdkColorSpace.srgb)._numbers;
    String byte(double n) =>
        (n.clamp(0, 1) * 255).round().toRadixString(16).padLeft(2, '0');
    return '#${rgb.map(byte).join()}${alpha < 1 ? byte(alpha) : ''}';
  }

  String format([SdkColorSpace? target, int precision = 5]) {
    target ??= space == SdkColorSpace.hsv ? SdkColorSpace.hsl : space;
    if (target == SdkColorSpace.hsv) target = SdkColorSpace.hsl;
    final bounded =
        target == SdkColorSpace.srgb ||
        target == SdkColorSpace.hsl ||
        target == SdkColorSpace.hwb;
    final color = bounded && space != target
        ? SdkColor(
            SdkColorSpace.srgb,
            convert(SdkColorSpace.srgb)._numbers.map((n) => n.clamp(0, 1)),
            alpha,
          ).convert(target)
        : convert(target);
    final rgb = target == SdkColorSpace.srgb,
        percent = target == SdkColorSpace.hsl || target == SdkColorSpace.hwb;
    final prefix = switch (target) {
      SdkColorSpace.srgb => 'rgb(',
      SdkColorSpace.linearSrgb ||
      SdkColorSpace.p3 ||
      SdkColorSpace.xyzD50 ||
      SdkColorSpace.xyzD65 => 'color(${target.css} ',
      _ => '${target.css}(',
    };
    String number(double n, double range) {
      final digits = range < 1
          ? 1
          : (math.log(range) / math.ln10 + 1e-10).floor() + 1;
      final value = double.parse(
        n.toStringAsFixed((precision - digits).clamp(0, 20)),
      );
      return value == 0
          ? '0'
          : value.toString().replaceFirst(RegExp(r'\.0$'), '');
    }

    String channel(int i) {
      final v = color.coords[i];
      if (v == null) return space == target ? 'none' : '0';
      if (rgb) return number(v.clamp(0, 1) * 255, 255);
      if (percent && i > 0) return '${number(v.clamp(0, 100), 100)}%';
      return number(
        v,
        i == _hueIndex(target!)
            ? 360
            : switch (target) {
                SdkColorSpace.lab => i == 0 ? 100 : 125,
                SdkColorSpace.lch => i == 0 ? 100 : 150,
                _ => 1,
              },
      );
    }

    return '$prefix${List.generate(3, channel).join(' ')}${alpha < 1 ? ' / ${number(alpha, 1)}' : ''})';
  }

  static int _hueIndex(SdkColorSpace space) => switch (space) {
    SdkColorSpace.hsl || SdkColorSpace.hsv || SdkColorSpace.hwb => 0,
    SdkColorSpace.lch || SdkColorSpace.oklch => 2,
    _ => -1,
  };

  static SdkColor? parse(String input) {
    final text = input.trim().toLowerCase(), s = _names[text] ?? text;
    final hex = RegExp(
      r'^#([0-9a-f]{3,4}|[0-9a-f]{6}|[0-9a-f]{8})$',
    ).firstMatch(s);
    if (hex != null) {
      var digits = hex[1]!;
      if (digits.length <= 4) {
        digits = digits.split('').map((c) => c + c).join();
      }
      double byte(int i) =>
          int.parse(digits.substring(i, i + 2), radix: 16) / 255;
      return SdkColor(SdkColorSpace.srgb, [
        byte(0),
        byte(2),
        byte(4),
      ], digits.length == 8 ? byte(6) : 1);
    }
    final call = RegExp(r'^([a-z]+)\(([^()]*)\)$').firstMatch(s);
    if (call == null) return null;
    final name = call[1]!, body = call[2]!.trim();
    final comma = body.contains(','), slash = body.split('/');
    if (slash.length > 2 ||
        comma &&
            (slash.length != 1 ||
                !const {'rgb', 'rgba', 'hsl', 'hsla'}.contains(name))) {
      return null;
    }
    final values = slash.first.trim();
    final parts = comma
        ? values.split(',').map((part) => part.trim()).toList()
        : values.split(RegExp(r'\s+'));
    String? opacity = slash.length == 2 ? slash.last.trim() : null;
    if (comma && parts.length == 4) opacity = parts.removeLast();
    if (comma && (opacity == 'none' || parts.contains('none'))) return null;
    final predefined = name == 'color';
    final css = predefined
        ? parts.removeAt(0)
        : switch (name) {
            'rgb' || 'rgba' => 'srgb',
            'hsla' => 'hsl',
            _ => name,
          };
    if (predefined &&
            !const {
              'srgb',
              'srgb-linear',
              'display-p3',
              'xyz',
              'xyz-d50',
              'xyz-d65',
            }.contains(css) ||
        !predefined &&
            !const {
              'rgb',
              'rgba',
              'hsl',
              'hsla',
              'hwb',
              'lab',
              'lch',
              'oklab',
              'oklch',
            }.contains(name) ||
        parts.length != 3) {
      return null;
    }
    final space = SdkColorSpace.values.firstWhere(
      (e) => e.css == (css == 'xyz' ? 'xyz-d65' : css),
    );
    double? read(String text, int i) {
      if (text == 'none') return null;
      final token = RegExp(
        r'^([+-]?(?:\d+(?:\.\d*)?|\.\d+)(?:e[+-]?\d+)?)(%|deg|rad|grad|turn)?$',
      ).firstMatch(text);
      if (token == null) throw const FormatException();
      final n = double.parse(token[1]!), unit = token[2] ?? '';
      if (!n.isFinite) throw const FormatException();
      if (i != 3 && i == _hueIndex(space)) {
        final factor = const {
          '': 1.0,
          'deg': 1.0,
          'turn': 360.0,
          'grad': .9,
          'rad': 180 / math.pi,
        }[unit];
        if (factor == null || !(n * factor).isFinite) {
          throw const FormatException();
        }
        return n * factor % 360;
      }
      if (unit != '' && unit != '%') throw const FormatException();
      if (i == 3) return (unit == '%' ? n / 100 : n).clamp(0, 1);
      if (!predefined && space == SdkColorSpace.srgb) {
        return (unit == '%' ? n / 100 : n / 255).clamp(0, 1);
      }
      final max = switch (space) {
        SdkColorSpace.lab => i == 0 ? 100.0 : 125.0,
        SdkColorSpace.lch => i == 0 ? 100.0 : 150.0,
        SdkColorSpace.oklab || SdkColorSpace.oklch => i == 0 ? 1.0 : .4,
        SdkColorSpace.hsl || SdkColorSpace.hwb => 100.0,
        _ => 1.0,
      };
      // Far beyond any gamut, and small enough for every conversion.
      final v = (unit == '%' ? n * max / 100 : n).clamp(-1e6, 1e6);
      if (i == 0 &&
          const {
            SdkColorSpace.lab,
            SdkColorSpace.lch,
            SdkColorSpace.oklab,
            SdkColorSpace.oklch,
          }.contains(space)) {
        return v.clamp(0, max);
      }
      if (i == 1 &&
          const {
            SdkColorSpace.lch,
            SdkColorSpace.oklch,
            SdkColorSpace.hsl,
          }.contains(space)) {
        return math.max(0, v);
      }
      return v;
    }

    try {
      return SdkColor(
        space,
        List.generate(3, (i) => read(parts[i], i)),
        opacity == null ? 1 : (read(opacity, 3) ?? 0),
      );
    } on FormatException {
      return null;
    }
  }
}

enum HueInterpolation { shorter, longer, increasing, decreasing }
