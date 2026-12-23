import 'dart:math' as math;
import 'change_request.dart';
import 'controller.dart';
import 'observation.dart';
import 'css_color.dart';

enum PickerChannel {
  hue,
  saturation,
  brightness,
  alpha,
  lightness,
  chroma,
  red,
  green,
  blue,
}

const _spaceChannels = {
  SdkColorSpace.hsv: [
    PickerChannel.hue,
    PickerChannel.saturation,
    PickerChannel.brightness,
  ],
  SdkColorSpace.hsl: [
    PickerChannel.hue,
    PickerChannel.saturation,
    PickerChannel.lightness,
  ],
  SdkColorSpace.srgb: [
    PickerChannel.red,
    PickerChannel.green,
    PickerChannel.blue,
  ],
  SdkColorSpace.oklch: [
    PickerChannel.lightness,
    PickerChannel.chroma,
    PickerChannel.hue,
  ],
};
double _scale(PickerChannel c, SdkColorSpace space) => switch (c) {
  PickerChannel.red || PickerChannel.blue || PickerChannel.green => 255,
  PickerChannel.lightness when space == SdkColorSpace.oklch => 100,
  _ => 1,
};

enum ColorReason { drag, key, input, swatch, eyeDropper, reset, imperative }

class PickerColor {
  const PickerColor._(
    this.hue,
    this.saturation,
    this.brightness,
    this.alpha, [
    this._source,
  ]);
  final SdkColor? _source;
  SdkColor get cssColor {
    final source = _source;
    if (source != null) return source;
    final (r, g, b) = rgb;
    return SdkColor(SdkColorSpace.srgb, [r, g, b], alpha);
  }

  factory PickerColor.fromCss(SdkColor source, {double fallbackHue = 0}) {
    final coords = source.toGamut().convert(SdkColorSpace.srgb).coords;
    final c = PickerColor.rgb(
      coords[0] ?? 0,
      coords[1] ?? 0,
      coords[2] ?? 0,
      source.alpha,
      fallbackHue,
    );
    return PickerColor._(c.hue, c.saturation, c.brightness, c.alpha, source);
  }
  factory PickerColor.hsv(double h, double s, double v, [double a = 1]) =>
      PickerColor._(
        h.clamp(0, 360),
        s.clamp(0, 1),
        v.clamp(0, 1),
        a.clamp(0, 1),
      );
  final double hue, saturation, brightness, alpha;
  factory PickerColor.rgb(
    double r,
    double g,
    double b, [
    double alpha = 1,
    double fallbackHue = 0,
  ]) {
    r = r.clamp(0, 1);
    g = g.clamp(0, 1);
    b = b.clamp(0, 1);
    final max = math.max(r, math.max(g, b)),
        min = math.min(r, math.min(g, b)),
        delta = max - min;
    final h = delta == 0
        ? fallbackHue
        : r == max
        ? 60 * ((g - b) / delta % 6)
        : g == max
        ? 60 * ((b - r) / delta + 2)
        : 60 * ((r - g) / delta + 4);
    return PickerColor.hsv(h, max == 0 ? 0 : delta / max, max, alpha);
  }
  factory PickerColor.hsl(double h, double s, double l, [double a = 1]) {
    final v = l + s * math.min(l, 1 - l);
    return PickerColor.hsv(h, v == 0 ? 0 : 2 * (1 - l / v), v, a);
  }
  (double, double, double) get rgb {
    final chroma = brightness * saturation,
        x = chroma * (1 - ((hue / 60) % 2 - 1).abs()),
        m = brightness - chroma;
    final (r, g, b) = switch ((hue ~/ 60) % 6) {
      0 => (chroma, x, 0.0),
      1 => (x, chroma, 0.0),
      2 => (0.0, chroma, x),
      3 => (0.0, x, chroma),
      4 => (x, 0.0, chroma),
      _ => (chroma, 0.0, x),
    };
    return (r + m, g + m, b + m);
  }

  String get hex {
    final (r, g, b) = rgb;
    String byte(double d) =>
        (d * 255).round().clamp(0, 255).toRadixString(16).padLeft(2, '0');
    return '#${byte(r)}${byte(g)}${byte(b)}${alpha < 1 ? byte(alpha) : ''}';
  }

  double channel(PickerChannel channel) => switch (channel) {
    PickerChannel.hue => hue,
    PickerChannel.saturation => saturation * 100,
    PickerChannel.brightness => brightness * 100,
    PickerChannel.alpha => alpha * 100,
    PickerChannel.red => rgb.$1 * 255,
    PickerChannel.green => rgb.$2 * 255,
    PickerChannel.blue => rgb.$3 * 255,
    PickerChannel.lightness =>
      cssColor.convert(SdkColorSpace.hsl).coords[2] ?? 0,
    PickerChannel.chroma =>
      cssColor.convert(SdkColorSpace.oklch).coords[1] ?? 0,
  };
  PickerColor change(PickerChannel channel, double value) {
    if (channel == PickerChannel.alpha && _source != null) {
      return PickerColor._(
        hue,
        saturation,
        brightness,
        (value / 100).clamp(0, 1),
        SdkColor(_source.space, _source.coords, value / 100),
      );
    }
    if (channel == PickerChannel.chroma ||
        channel == PickerChannel.lightness ||
        channel == PickerChannel.red ||
        channel == PickerChannel.green ||
        channel == PickerChannel.blue) {
      final space = channel == PickerChannel.chroma
          ? SdkColorSpace.oklch
          : channel == PickerChannel.lightness
          ? SdkColorSpace.hsl
          : SdkColorSpace.srgb;
      final next = cssColor.convert(space).coords.toList();
      final index = _spaceChannels[space]!.indexOf(channel);
      next[index] = value / _scale(channel, space);
      return PickerColor.fromCss(
        SdkColor(space, next, alpha),
        fallbackHue: hue,
      );
    }
    return PickerColor.hsv(
      channel == PickerChannel.hue ? value : hue,
      channel == PickerChannel.saturation ? value / 100 : saturation,
      channel == PickerChannel.brightness ? value / 100 : brightness,
      channel == PickerChannel.alpha ? value / 100 : alpha,
    );
  }

  static PickerColor? parse(String text, {double fallbackHue = 0}) {
    final source = SdkColor.parse(text);
    return source == null
        ? null
        : PickerColor.fromCss(source, fallbackHue: fallbackHue);
  }
}

class ColorPickerController with ControllerNotifications {
  ColorPickerController({
    String initial = '#000000',
    this.disabled = false,
    this.readOnly = false,
    this.controlled = false,
    this.format,
    this.space = SdkColorSpace.hsv,
    this.gamut = SdkColorSpace.srgb,
    this.onChange,
    this.onCommit,
  }) : _initial =
           PickerColor.parse(initial) ??
           (throw FormatException('Invalid initial color', initial)) {
    if (gamut != null &&
        gamut != SdkColorSpace.srgb &&
        gamut != SdkColorSpace.p3) {
      throw ArgumentError.value(gamut, 'gamut');
    }
    if (!_spaceChannels.containsKey(space)) {
      throw ArgumentError.value(space, 'space');
    }
    _color = _initial;
  }
  final bool disabled, readOnly, controlled;
  final SdkColorSpace? format;

  /// The colors the value may hold: sRGB, P3's wider ones, or null for any
  /// color, so nothing is mapped.
  final SdkColorSpace? gamut;
  final SdkColorSpace space;
  List<PickerChannel> get channels => [
    ..._spaceChannels[space]!,
    PickerChannel.alpha,
  ];
  PickerChannel get xAxis => switch (space) {
    SdkColorSpace.oklch => PickerChannel.chroma,
    SdkColorSpace.srgb => PickerChannel.red,
    _ => PickerChannel.saturation,
  };
  PickerChannel get yAxis => switch (space) {
    SdkColorSpace.hsv => PickerChannel.brightness,
    SdkColorSpace.srgb => PickerChannel.green,
    _ => PickerChannel.lightness,
  };
  PickerChannel get sliderAxis =>
      space == SdkColorSpace.srgb ? PickerChannel.blue : PickerChannel.hue;
  double maximum(PickerChannel channel) => switch (channel) {
    PickerChannel.hue => 360,
    PickerChannel.chroma => .4,
    PickerChannel.red || PickerChannel.green || PickerChannel.blue => 255,
    _ => 100,
  };
  double step(PickerChannel channel) => channel == PickerChannel.chroma
      ? 0.001
      : channel == PickerChannel.lightness && space == SdkColorSpace.oklch
      ? 0.1
      : 1;
  double channelValue(PickerChannel ch) => _channelValue(color, ch);

  /// [channelValue] on the color the next step builds on: the one a controlled
  /// change asked for in this tick, or else the rendered one.
  double latestChannelValue(PickerChannel ch) =>
      _channelValue(_latest.value, ch);
  double _channelValue(PickerColor color, PickerChannel ch) {
    if (ch == PickerChannel.alpha || space == SdkColorSpace.hsv) {
      return color.channel(ch);
    }
    final i = _spaceChannels[space]!.indexOf(ch);
    if (i < 0) throw ArgumentError.value(ch, 'channel');
    return ((color.cssColor.convert(space).coords[i] ??
                (ch == PickerChannel.hue ? color.hue : 0)) *
            _scale(ch, space))
        .clamp(0, maximum(ch));
  }

  SdkColor _withChannels(PickerColor color, Map<PickerChannel, double> values) {
    final current = color.cssColor.convert(space);
    final next = current.coords.toList();
    for (final entry in values.entries) {
      final index = _spaceChannels[space]!.indexOf(entry.key);
      if (index < 0) throw ArgumentError.value(entry.key);
      next[index] =
          entry.value.clamp(0, maximum(entry.key)) / _scale(entry.key, space);
    }
    return SdkColor(space, next, color.alpha);
  }

  SdkColor areaColorAt(double x, double y) => _areaColorAt(color, x, y);
  SdkColor _areaColorAt(PickerColor color, double x, double y) =>
      space == SdkColorSpace.hsv
      ? PickerColor.hsv(color.hue, x, 1 - y, color.alpha).cssColor
      : _withChannels(color, {
          xAxis: x * maximum(xAxis),
          yAxis: (1 - y) * maximum(yAxis),
        });

  /// The vivid hue track is independent of the current color and opacity.
  String? channelSpectrum(
    PickerChannel channel, {
    String direction = 'to right',
  }) {
    if (channel != PickerChannel.hue || space == SdkColorSpace.srgb) {
      return null;
    }
    String stop(double hue) {
      if (space != SdkColorSpace.oklch) return 'hsl(${hue.toInt()} 100% 50%)';
      var low = 0.0, high = 0.4;
      SdkColor sample(double chroma) => SdkColor(space, [0.7, chroma, hue]);
      while (high - low > 0.0005) {
        final mid = (high + low) / 2;
        if (sample(mid).inGamut()) {
          low = mid;
        } else {
          high = mid;
        }
      }
      return sample((low * 1000).floor() / 1000).format(space);
    }

    final stops = List.generate(13, (i) => stop(i * 30.0));
    return 'linear-gradient($direction, ${stops.join(', ')})';
  }

  /// A slider track for [channel]: a CSS gradient through its range with the
  /// other channels held, opaque except on the alpha track, which keeps its
  /// transparency. A renderer writes it as `--color-slider-background`.
  String channelGradient(
    PickerChannel channel, {
    String direction = 'to right',
  }) {
    final count = channel == PickerChannel.hue
        ? 13
        : channel == PickerChannel.alpha
        ? 2
        : 5;
    String stop(double value) {
      var css = space == SdkColorSpace.hsv || channel == PickerChannel.alpha
          ? color.change(channel, value).cssColor
          : _withChannels(color, {channel: value});
      if (channel != PickerChannel.alpha) {
        css = SdkColor(css.space, css.coords);
      }
      return css.format(space == SdkColorSpace.hsv ? SdkColorSpace.hsl : space);
    }

    final stops = [
      for (var at = 0; at < count; at++)
        stop(maximum(channel) * at / (count - 1)),
    ];
    return 'linear-gradient($direction, ${stops.join(', ')})';
  }

  final void Function(ValueChange<PickerColor, ColorReason>)? onChange;
  final void Function(PickerColor, ColorReason)? onCommit;
  final PickerColor _initial;
  late PickerColor _color;
  PickerColor get color => _color;
  late final _latest = LatestValue<PickerColor>(() => _color);
  String get value => serialize(color);

  /// Whether [text] is the same swatch: it looks alike once both colors are
  /// shown in the gamut, whatever it's written in.
  bool matches(String text) {
    final other = SdkColor.parse(text);
    return other != null &&
        (other.alpha - color.alpha).abs() < 0.005 &&
        _shown(other).distance(shown) < 0.002;
  }

  SdkColor _shown(SdkColor color) {
    final gamut = this.gamut;
    return gamut == null ? color : color.toGamut(gamut);
  }

  /// The color the parts show: the color fit into the gamut, if there is one.
  SdkColor get shown => _shown(color.cssColor);

  /// A name screen readers say for the shown color, like "dark vivid blue".
  String get label => describeColor(shown);

  String serialize(PickerColor value) {
    final css = _shown(value.cssColor);
    return format == null && space == SdkColorSpace.hsv
        ? css.hex
        : css.format(format ?? space);
  }

  bool _changed = false;
  PickerColor? _accepted;
  void begin() {
    _changed = false;
    _accepted = null;
  }

  /// Ends an interaction: a color outside the gamut fits it, and the color
  /// commits if it changed.
  void commit(ColorReason reason) {
    if (_changed) {
      var held = _accepted!;
      final gamut = this.gamut;
      if (gamut != null && !held.cssColor.inGamut(gamut)) {
        held = PickerColor.fromCss(
          held.cssColor.toGamut(gamut),
          fallbackHue: held.hue,
        );
        if (!controlled) sync(held);
      }
      onCommit?.call(held, reason);
    }
    begin();
  }

  // Keys commit when they come up, so holding one commits once.
  bool _keyHeld = false;

  /// Whether a key is down on a thumb, since [holdKey].
  bool get keyHeld => _keyHeld;

  /// A key went down on a thumb: steps it and its repeats make with
  /// `finish: false` commit once, on [releaseKey].
  void holdKey() {
    if (_keyHeld) return;
    _keyHeld = true;
    begin();
  }

  /// The held key came up, or focus left while it was down: what it changed
  /// commits, once.
  void releaseKey() {
    if (!_keyHeld) return;
    _keyHeld = false;
    commit(ColorReason.key);
  }

  final _colorRequest = ChangeRequest();

  void sync(PickerColor next) {
    _colorRequest.sync(() {
      _latest.clear();
      _color = next;
      notifyListeners();
    });
  }

  bool setColor(PickerColor next, ColorReason reason, {bool finish = true}) {
    final color = _latest.value;
    if (disabled ||
        readOnly ||
        color.hue == next.hue &&
            color.saturation == next.saturation &&
            color.brightness == next.brightness &&
            color.alpha == next.alpha &&
            color.cssColor.distance(next.cssColor) < 1e-9) {
      return false;
    }
    final change = ValueChange(next, reason);
    final accepted = _colorRequest.run(
      () {
        onChange?.call(change);
        return !change.cancelled;
      },
      () {
        _changed = true;
        _accepted = next;
        if (controlled) {
          _latest.ask(next);
        } else {
          sync(next);
        }
      },
    );
    if (!accepted) return false;
    if (finish) commit(reason);
    return true;
  }

  void bindObservation(
    ValueObservationBinding<String> binding,
    ObservationRegistry? registry, {
    required String label,
  }) {
    bool write(String css) {
      final parsed = PickerColor.parse(css, fallbackHue: color.hue);
      if (parsed == null) return false;
      final expected = serialize(parsed);
      return value == expected ||
          setColor(parsed, ColorReason.imperative) && value == expected;
    }

    binding.bind(
      registry,
      this,
      component: 'color-picker',
      key: 'value',
      action: 'setValue',
      label: label,
      locked: () => disabled || readOnly,
      read: () => value,
      write: write,
      extraActions: () => {
        'setValue': (args) =>
            args.length == 1 &&
            args.single is String &&
            write(args.single as String),
      },
    );
  }

  bool setText(String text, {ColorReason reason = ColorReason.input}) {
    final next = PickerColor.parse(text, fallbackHue: _latest.value.hue);
    if (next == null) return false;
    return setColor(next, reason);
  }

  bool channel(
    PickerChannel channel,
    double value, {
    ColorReason reason = ColorReason.key,
    bool finish = true,
  }) {
    final color = _latest.value;
    return setColor(
      space == SdkColorSpace.hsv || channel == PickerChannel.alpha
          ? color.change(channel, value)
          : PickerColor.fromCss(
              _withChannels(color, {channel: value}),
              fallbackHue: channel == PickerChannel.hue ? value : color.hue,
            ),
      reason,
      finish: finish,
    );
  }

  bool area(
    double x,
    double y, {
    ColorReason reason = ColorReason.drag,
    bool finish = false,
  }) {
    final color = _latest.value;
    return setColor(
      space == SdkColorSpace.hsv
          ? PickerColor.hsv(color.hue, x, 1 - y, color.alpha)
          : PickerColor.fromCss(
              _areaColorAt(color, x, y),
              fallbackHue: color.hue,
            ),
      reason,
      finish: finish,
    );
  }

  bool reset() => setColor(_initial, ColorReason.reset);
}

const _hueNames = [
  (20.0, 'pink'),
  (45.0, 'red'),
  (70.0, 'orange'),
  (110.0, 'yellow'),
  (135.0, 'lime'),
  (170.0, 'green'),
  (215.0, 'cyan'),
  (270.0, 'blue'),
  (320.0, 'purple'),
  (350.0, 'magenta'),
  (360.0, 'pink'),
];

/// A name screen readers say for [color], like "dark vivid blue", in English.
String describeColor(SdkColor color) {
  if (color.alpha == 0) return 'transparent';
  final coords = color.convert(SdkColorSpace.oklch).coords;
  final lightness = coords[0] ?? 0, chroma = coords[1] ?? 0;
  final angle = coords[2] ?? 0;
  final opacity = color.alpha < 1
      ? ', ${(color.alpha * 100).round()}% opaque'
      : '';
  if (chroma < 0.02) {
    final gray = lightness < 0.15
        ? 'black'
        : lightness > 0.97
        ? 'white'
        : null;
    if (gray != null) return gray + opacity;
  }
  final tone = lightness < 0.45
      ? 'dark '
      : lightness > 0.82
      ? 'light '
      : '';
  final strength = chroma < 0.02
      ? ''
      : chroma < 0.08
      ? 'grayish '
      : chroma > 0.2
      ? 'vivid '
      : '';
  final name = chroma < 0.02
      ? 'gray'
      : _hueNames.firstWhere((entry) => angle % 360 < entry.$1).$2;
  return '$tone$strength$name$opacity';
}
