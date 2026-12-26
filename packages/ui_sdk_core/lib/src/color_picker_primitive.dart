import 'color_picker.dart';
import 'controller.dart';
import 'css_color.dart';
import 'observation.dart';
import 'primitive.dart';
import 'primitive_schema.dart';

class SdkColorPickerOptions {
  /// Renders [controller]'s color.
  const SdkColorPickerOptions({
    required this.id,
    required ColorPickerController this.controller,
    this.label = 'Color',
    this.swatches = const [],
    this.name,
    this.form,
    this.required = false,
  }) : value = null,
       defaultValue = '#000000',
       onValueChange = null,
       onValueCommit = null,
       space = SdkColorSpace.hsv,
       format = null,
       gamut = SdkColorSpace.srgb,
       disabled = false,
       readOnly = false;

  /// A non-null [value] gives ownership of the color to the caller.
  const SdkColorPickerOptions.declarative({
    required this.id,
    this.label = 'Color',
    this.value,
    this.defaultValue = '#000000',
    this.onValueChange,
    this.onValueCommit,
    this.space = SdkColorSpace.hsv,
    this.format,
    this.gamut = SdkColorSpace.srgb,
    this.disabled = false,
    this.readOnly = false,
    this.required = false,
    this.swatches = const [],
    this.name,
    this.form,
  }) : controller = null;

  /// Prefixes the text and hidden input ids.
  final String id;
  final ColorPickerController? controller;
  final String label;
  final String? value, name, form;
  final String defaultValue;
  final void Function(ValueChange<PickerColor, ColorReason> change)?
  onValueChange;
  final void Function(PickerColor color, ColorReason reason)? onValueCommit;
  final SdkColorSpace space;

  /// The colors the value may hold; null allows any color.
  final SdkColorSpace? gamut;
  final SdkColorSpace? format;
  final bool disabled, readOnly, required;
  final List<String> swatches;
}

/// The two-dimensional area. [x] and [y] run from 0 to 1, top-left first.
/// Call [drag] while the pointer moves and [release] when it lifts. [key]
/// steps for a keydown; call [keyUp] when the key comes up, or focus leaves
/// while it's down, so a held key commits once.
typedef ColorAreaState = ({
  double x,
  double y,
  PickerChannel xChannel,
  PickerChannel yChannel,
  String color,
  bool disabled,
  bool Function(double x, double y) drag,
  void Function() release,
  bool Function(String key, {bool shift}) key,
  void Function() keyUp,
});

/// A channel slider or input. [value] runs from 0 to [max]. A [key] step
/// commits on [keyUp], as on the area.
typedef ColorChannelState = ({
  PickerChannel channel,
  double value,
  double max,
  double step,
  bool disabled,
  bool Function(double value) set,
  bool Function(String key, {bool shift}) key,
  void Function() keyUp,
});
typedef ColorFormState = ({
  String id,
  String? name,
  String? form,
  String value,
  bool required,
  bool disabled,
});

typedef ColorPickerParts = ({
  PrimitiveSlot<void, ({String value, String hex, bool disabled})> root,
  PrimitiveSlot<void, ColorAreaState> area,
  PrimitiveSlot<void, ColorAreaState> areaThumb,
  PrimitiveSlot<void, ColorAreaState> areaCanvas,
  PrimitiveSlot<PickerChannel?, ColorChannelState> slider,
  PrimitiveSlot<PickerChannel?, ColorChannelState> sliderThumb,
  PrimitiveSlot<
    void,
    ({
      String id,
      String text,
      bool disabled,
      bool readOnly,
      bool Function(String text) commit,
    })
  >
  input,
  PrimitiveSlot<PickerChannel, ColorChannelState> channelInput,
  PrimitiveSlot<void, ({String color, String hex, String label})> swatch,
  PrimitiveSlot<void, ({bool disabled})> eyeDropper,
  PrimitiveSlot<void, ({List<String> colors})> swatches,
  PrimitiveSlot<
    String,
    ({
      String color,
      String label,
      bool selected,
      bool disabled,
      bool Function() press,
    })
  >
  swatchItem,
  PrimitiveSlot<void, ColorFormState> hiddenInput,
});

class ColorPickerApi {
  ColorPickerApi._(this._context) {
    SdkColorPickerOptions? previous;
    void bind(SdkColorPickerOptions options) {
      final old = previous;
      previous = options;
      if (options.controller case final supplied?) {
        _use(supplied);
      } else if (old == null ||
          old.controller != null ||
          (old.value == null) != (options.value == null) ||
          old.space != options.space ||
          old.format != options.format ||
          old.gamut != options.gamut ||
          old.disabled != options.disabled ||
          old.readOnly != options.readOnly) {
        _use(_build(keep: old != null));
      } else if (options.value case final value?
          when !_controller.matches(value)) {
        if (PickerColor.parse(value, fallbackHue: _controller.color.hue)
            case final parsed?) {
          _controller.sync(parsed);
        }
      }
      _context.notifyListeners();
    }

    bind(_context.options);
    _context.onOptions(bind);
    _context.onDispose(() => _detach?.call());
  }

  final PrimitiveContext<SdkColorPickerOptions, String> _context;
  late ColorPickerController _controller;
  void Function()? _detach;

  ColorPickerController get controller => _controller;
  SdkColorPickerOptions get options => _context.options;
  String get id => options.id;
  bool get disabled => _controller.disabled || _context.formDisabled;
  bool get _locked => !_context.mounted || disabled || _controller.readOnly;

  bool setValue(String css) {
    if (!_context.mounted || _controller.disabled || _controller.readOnly) {
      return false;
    }
    final parsed = PickerColor.parse(css, fallbackHue: _controller.color.hue);
    if (parsed == null) return false;
    final expected = _controller.serialize(parsed);
    return _controller.value == expected ||
        _controller.setColor(parsed, ColorReason.imperative) &&
            _controller.value == expected;
  }

  /// Restores the default color when the owning form resets.
  void reset() {
    if (_context.mounted) _controller.reset();
  }

  ColorPickerController _build({required bool keep}) {
    final o = options;
    return ColorPickerController(
      initial: o.value ?? (keep ? _controller.value : o.defaultValue),
      controlled: o.value != null,
      space: o.space,
      format: o.format,
      gamut: o.gamut,
      disabled: o.disabled,
      readOnly: o.readOnly,
      onChange: (change) => _context.options.onValueChange?.call(change),
      onCommit: (color, reason) =>
          _context.options.onValueCommit?.call(color, reason),
    );
  }

  void _use(ColorPickerController next) {
    if (_detach != null && identical(next, _controller)) return;
    _detach?.call();
    _controller = next;
    _detach = _context.listenTo(next, () {
      if (!_context.setState(next.value)) _context.notifyListeners();
    });
    _context.setState(next.value);
  }

  // A tenth of the channel's range, as PageUp and PageDown move.
  bool _page(PickerChannel channel, int direction) {
    final c = _controller, max = c.maximum(channel);
    return _set(
      channel,
      (c.latestChannelValue(channel) + max / 10 * direction)
          .clamp(0, max)
          .toDouble(),
    );
  }

  bool _nudge(PickerChannel channel, int direction, bool shift) {
    final c = _controller;
    return _set(
      channel,
      c.latestChannelValue(channel) +
          c.step(channel) * (shift ? 10 : 1) * direction,
    );
  }

  // A key's step, which commits when the key comes up.
  bool _set(PickerChannel channel, double value) =>
      _controller.channel(channel, value, finish: false);

  // Runs a key's step while the key is held, so its repeats commit once, on
  // [_keyUp]. Keys it doesn't handle hold nothing.
  bool _key(bool Function()? step) {
    if (step == null) return false;
    _controller.holdKey();
    return step();
  }

  void _keyUp() {
    if (_context.mounted) _controller.releaseKey();
  }

  ColorAreaState _area() {
    final c = _controller;
    return (
      x: c.channelValue(c.xAxis) / c.maximum(c.xAxis),
      y: 1 - c.channelValue(c.yAxis) / c.maximum(c.yAxis),
      xChannel: c.xAxis,
      yChannel: c.yAxis,
      color: c.value,
      disabled: disabled,
      drag: (x, y) => !_locked && c.area(x.clamp(0.0, 1.0), y.clamp(0.0, 1.0)),
      release: () {
        if (_context.mounted) c.commit(ColorReason.drag);
      },
      key: (key, {shift = false}) {
        if (_locked) return false;
        return _key(switch (key) {
          'ArrowLeft' => () => _nudge(c.xAxis, -1, shift),
          'ArrowRight' => () => _nudge(c.xAxis, 1, shift),
          'ArrowDown' => () => _nudge(c.yAxis, -1, shift),
          'ArrowUp' => () => _nudge(c.yAxis, 1, shift),
          'PageUp' => () => _page(c.yAxis, 1),
          'PageDown' => () => _page(c.yAxis, -1),
          'Home' => () => _set(c.xAxis, 0),
          'End' => () => _set(c.xAxis, c.maximum(c.xAxis)),
          _ => null,
        });
      },
      keyUp: _keyUp,
    );
  }

  ColorChannelState _channel(PickerChannel? requested) {
    final c = _controller, channel = requested ?? c.sliderAxis;
    return (
      channel: channel,
      value: c.channelValue(channel),
      max: c.maximum(channel),
      step: c.step(channel),
      disabled: disabled,
      set: (value) =>
          !_locked && c.channel(channel, value.clamp(0, c.maximum(channel))),
      key: (key, {shift = false}) {
        if (_locked) return false;
        return _key(switch (key) {
          'ArrowLeft' || 'ArrowDown' => () => _nudge(channel, -1, shift),
          'ArrowRight' || 'ArrowUp' => () => _nudge(channel, 1, shift),
          'PageUp' => () => _page(channel, 1),
          'PageDown' => () => _page(channel, -1),
          'Home' => () => _set(channel, 0),
          'End' => () => _set(channel, c.maximum(channel)),
          _ => null,
        });
      },
      keyUp: _keyUp,
    );
  }

  Map<String, AgentMethod> _agentActions() {
    if (disabled || _controller.readOnly) return const {};
    return {
      'setValue': (args) =>
          args.length == 1 &&
          args.single is String &&
          setValue(args.single as String),
    };
  }
}

final colorPickerPrimitive =
    PrimitiveDefinition<
      SdkColorPickerOptions,
      String,
      ColorPickerApi,
      ColorPickerParts
    >(
      name: 'colorPicker',
      schema: primitiveSchemas['colorPicker']!,
      initial: (options) =>
          options.controller?.value ?? options.value ?? options.defaultValue,
      api: ColorPickerApi._,
      observedKey: 'value',
      restore: (api, value) => api.setValue(value),
      agentActions: (_, api) => api._agentActions(),
      parts: (_, api) => (
        root: PrimitiveSlot(
          (_) => (
            value: api.controller.value,
            hex: api.controller.color.hex,
            disabled: api.disabled,
          ),
        ),
        area: PrimitiveSlot((_) => api._area()),
        areaThumb: PrimitiveSlot((_) => api._area()),
        areaCanvas: PrimitiveSlot((_) => api._area()),
        slider: PrimitiveSlot(api._channel),
        sliderThumb: PrimitiveSlot(api._channel),
        input: PrimitiveSlot(
          (_) => (
            id: '${api.id}-text',
            text: api.controller.value,
            disabled: api.disabled,
            readOnly: api.controller.readOnly,
            commit: (text) => !api._locked && api.controller.setText(text),
          ),
        ),
        channelInput: PrimitiveSlot(api._channel),
        swatch: PrimitiveSlot(
          (_) => (
            color: api.controller.value,
            hex: api.controller.color.hex,
            label: api.controller.label,
          ),
        ),
        eyeDropper: PrimitiveSlot(
          (_) => (disabled: api.disabled || api.controller.readOnly),
        ),
        swatches: PrimitiveSlot((_) => (colors: api.options.swatches)),
        swatchItem: PrimitiveSlot(
          (color) => (
            color: color,
            label: switch (SdkColor.parse(color)) {
              final parsed? => describeColor(parsed),
              null => color,
            },
            selected: api.controller.matches(color),
            disabled: api.disabled || api.controller.readOnly,
            press: () =>
                !api._locked &&
                api.controller.setText(color, reason: ColorReason.swatch),
          ),
        ),
        hiddenInput: PrimitiveSlot(
          (_) => (
            id: '${api.id}-value',
            name: api.options.name,
            form: api.options.form,
            value: api.controller.value,
            required: api.options.required,
            disabled: api.disabled,
          ),
        ),
      ),
    );
