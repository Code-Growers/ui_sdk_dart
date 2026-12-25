import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:image/image.dart' as img;
import 'change_request.dart';
import 'controller.dart';
import 'observation.dart';

typedef CropValue = ({
  int x,
  int y,
  int width,
  int height,
  int rotation,
  bool flipX,
  bool flipY,
});

enum CropHandle { move, n, ne, e, se, s, sw, w, nw }

extension CropHandleInfo on CropHandle {
  bool get vertical => this == CropHandle.n || this == CropHandle.s;
  bool get horizontal => this == CropHandle.e || this == CropHandle.w;
  String get label => switch (this) {
    CropHandle.move => 'Crop selection',
    CropHandle.n => 'Top edge',
    CropHandle.ne => 'Top right corner',
    CropHandle.e => 'Right edge',
    CropHandle.se => 'Bottom right corner',
    CropHandle.s => 'Bottom edge',
    CropHandle.sw => 'Bottom left corner',
    CropHandle.w => 'Left edge',
    CropHandle.nw => 'Top left corner',
  };
  double get across => name.contains('w')
      ? 0
      : name.contains('e')
      ? 1
      : .5;
  double get down => name.contains('n')
      ? 0
      : name.contains('s')
      ? 1
      : .5;
}

enum CropLoadStatus { loading, loaded, error }

enum CropReason {
  imageLoad,
  drag,
  key,
  zoom,
  wheel,
  rotate,
  flip,
  reset,
  imperative,

  /// The ratio changed, and the crop was fitted to it about its middle.
  aspectRatioChange,
}

class ImageCropperController with ControllerNotifications {
  ImageCropperController({
    int? width,
    int? height,
    this.initialCrop,
    this.circle = false,
    double? aspect,
    this.minWidth = 1,
    this.minHeight = 1,
    this.maxZoom = 10,
    this.frame = false,
    this.disabled = false,
    this.controlled = false,
    this.onChange,
    this.onCommit,
  }) : _aspect = aspect,
       _width = width ?? 1,
       _height = height ?? 1,
       inferDimensions = width == null && height == null,
       _status = width == null
           ? CropLoadStatus.loading
           : CropLoadStatus.loaded {
    if ((width == null) != (height == null) ||
        _width < 1 ||
        _height < 1 ||
        minWidth < 1 ||
        minHeight < 1 ||
        !maxZoom.isFinite ||
        maxZoom < 1 ||
        aspect != null && (!aspect.isFinite || aspect <= 0)) {
      throw ArgumentError('Invalid crop dimensions or constraints');
    }
    _value = _initial = _defaultCrop();
    if (!inferDimensions && initialCrop != null) {
      _value = _initial = _bounded(initialCrop!);
    }
  }

  CropValue _defaultCrop() {
    final w = math.min(width.toDouble(), height * (aspect ?? width / height)),
        h = aspect == null ? height.toDouble() : w / aspect!;
    final scale = frame
        ? 1.0
        : math.min(
            1.0,
            math.max(
              .8,
              math.max(1 / maxZoom, math.max(minWidth / w, minHeight / h)),
            ),
          );
    return _rect(
      (width - w * scale) / 2,
      (height - h * scale) / 2,
      w * scale,
      h * scale,
      0,
      false,
      false,
    );
  }

  final bool inferDimensions, circle;
  final CropValue? initialCrop;
  CropLoadStatus _status;
  CropLoadStatus get status => _status;
  CropValue? get crop =>
      status == CropLoadStatus.loaded && _hasCrop ? value : null;
  bool _hasCrop = true, _everLoaded = false;
  Object? _source;
  CropValue? _ownerCrop;
  int _width, _height;
  int get width => _width;
  int get height => _height;
  final int minWidth, minHeight;

  void startImage(Object source) {
    if (!inferDimensions || source == _source) return;
    // The first image starts while the cropper already shows loading, so a
    // renderer may call this while it builds.
    final visible = _status != CropLoadStatus.loading || dragging;
    _source = source;
    _status = CropLoadStatus.loading;
    _hasCrop = false;
    _original = _start = _accepted = null;
    abandonZoom();
    if (visible) notifyListeners();
  }

  void failImage(Object source) {
    if (!inferDimensions ||
        source != _source ||
        _status == CropLoadStatus.error) {
      return;
    }
    _status = CropLoadStatus.error;
    _hasCrop = false;
    notifyListeners();
  }

  void loadImage(Object source, int width, int height) {
    if (!inferDimensions ||
        source != _source ||
        status == CropLoadStatus.loaded) {
      return;
    }
    if (width <= 0 || height <= 0) {
      failImage(source);
      return;
    }
    _width = width;
    _height = height;
    _status = CropLoadStatus.loaded;
    final supplied = controlled
        ? _ownerCrop ?? initialCrop
        : !_everLoaded
        ? initialCrop
        : null;
    _everLoaded = true;
    _initial = supplied == null ? _defaultCrop() : _bounded(supplied);
    if (supplied == null) {
      final e = ValueChange(_initial, CropReason.imageLoad);
      onChange?.call(e);
      if (source != _source) return;
      if (!e.cancelled && !controlled) {
        _value = _initial;
        _hasCrop = true;
      }
      if (!e.cancelled) onCommit?.call(_initial, CropReason.imageLoad);
    } else {
      _value = _initial;
      _hasCrop = true;
    }
    notifyListeners();
  }

  final double maxZoom;
  double? _aspect;

  /// The width-to-height ratio a crop keeps, or null for any.
  double? get aspect => _aspect;

  /// Changes the ratio a crop keeps. A loaded crop off the new ratio is
  /// fitted to it about its middle, at the same zoom where it can be, and
  /// reported as [CropReason.aspectRatioChange]. Clearing the ratio keeps the
  /// crop. Returns whether the crop changed.
  bool setAspect(double? next) {
    if (next != null && (!next.isFinite || next <= 0)) {
      throw ArgumentError.value(next, 'aspect');
    }
    if (next == _aspect) return false;
    _aspect = next;
    final v = _latest.value;
    if (next == null ||
        crop == null ||
        (v.width / next - v.height).abs() <= 1) {
      notifyListeners();
      return false;
    }
    final sw = _shownWidth(v), sh = _shownHeight(v);
    final fullWidth = math.min(sw.toDouble(), sh * next);
    final smallest = _size(0, 0, sw, sh, next).$1;
    final scale = math.min(_zoomOf(v), fullWidth / smallest);
    final w = fullWidth / scale, h = fullWidth / next / scale;
    final changed = _write(
      _rect(
        v.x + v.width / 2 - w / 2,
        v.y + v.height / 2 - h / 2,
        w,
        h,
        v.rotation,
        v.flipX,
        v.flipY,
      ),
      CropReason.aspectRatioChange,
    );
    if (!changed) notifyListeners();
    return changed;
  }

  final bool frame, disabled, controlled;
  final void Function(ValueChange<CropValue, CropReason>)? onChange;
  final void Function(CropValue, CropReason)? onCommit;
  late CropValue _initial, _value;
  CropValue get value => _value;
  late final _latest = LatestValue<CropValue>(() => _value);

  // The commands below build on the crop a controlled change asked for in this
  // tick, whose rotation can differ from the rendered one's.
  int _shownWidth(CropValue v) => v.rotation % 180 == 0 ? width : height;
  int _shownHeight(CropValue v) => v.rotation % 180 == 0 ? height : width;
  double _zoomOf(CropValue v) =>
      math.min(_shownWidth(v) / v.width, _shownHeight(v) / v.height);

  /// The crop and zoom the next command builds on: those a controlled change
  /// asked for in this tick, or else the rendered ones.
  CropValue get latestValue => _latest.value;
  double get latestZoom => _zoomOf(latestValue);
  int get shownWidth => value.rotation % 180 == 0 ? width : height;
  int get shownHeight => value.rotation % 180 == 0 ? height : width;
  double get zoom =>
      math.min(shownWidth / value.width, shownHeight / value.height);
  CropValue _rect(
    double x,
    double y,
    double w,
    double h,
    int rotation,
    bool flipX,
    bool flipY,
  ) {
    final sw = rotation % 180 == 0 ? width : height,
        sh = rotation % 180 == 0 ? height : width;
    final rw = w.round().clamp(1, sw), rh = h.round().clamp(1, sh);
    return (
      // Clamp against the rounded size, so a rounded crop stays inside.
      x: x.clamp(0, math.max(0, sw - rw)).round(),
      y: y.clamp(0, math.max(0, sh - rh)).round(),
      width: rw,
      height: rh,
      rotation: rotation,
      flipX: flipX,
      flipY: flipY,
    );
  }

  CropValue? _original, _start, _accepted, _zoomStart, _zoomAccepted;
  CropReason? _zoomReason;
  int _focusRequest = 0;
  int get focusRequest => _focusRequest;
  void focus() {
    if (disabled || crop == null) return;
    _focusRequest++;
    notifyListeners();
  }

  bool get dragging => _start != null;
  void begin() {
    if (!disabled && crop != null) {
      if (_zoomReason case final reason?) finishZoom(reason: reason);
      _original = _start = _latest.value;
      _accepted = null;
      notifyListeners();
    }
  }

  /// Starts a new pointer baseline inside the same drag and commit.
  void rebase() {
    if (dragging) _start = _latest.value;
  }

  bool pinch(
    double factor, {
    required double startX,
    required double startY,
    required double focalX,
    required double focalY,
  }) {
    final v = _start;
    if (!frame || v == null || !factor.isFinite || factor <= 0) return false;
    final (w, h) = _size(
      v.width / factor,
      v.height / factor,
      shownWidth,
      shownHeight,
      aspect ?? v.width / v.height,
    );
    return _write(
      _rect(
        v.x + startX * v.width - focalX * w,
        v.y + startY * v.height - focalY * h,
        w,
        h,
        v.rotation,
        v.flipX,
        v.flipY,
      ),
      CropReason.drag,
    );
  }

  void cancelDrag() {
    if (_original case final initial?) {
      _write(initial, CropReason.drag);
      finish();
    }
  }

  void finish() {
    if (!dragging) return;
    final next = _accepted, initial = _original;
    _original = _start = _accepted = null;
    notifyListeners();
    if (next != null && next != initial) onCommit?.call(next, CropReason.drag);
  }

  final _cropRequest = ChangeRequest();

  bool _write(CropValue next, CropReason reason, {bool zoomInput = false}) {
    if (disabled || crop == null || next == _latest.value) return false;
    final e = ValueChange(next, reason);
    final accepted = _cropRequest.run(
      () {
        onChange?.call(e);
        return !e.cancelled;
      },
      () {
        if (controlled) {
          _latest.ask(next);
        } else {
          _value = next;
          notifyListeners();
        }
      },
    );
    if (!accepted) return false;
    if (reason == CropReason.drag) {
      _accepted = next;
    } else if (zoomInput) {
      _zoomAccepted = next;
    } else {
      onCommit?.call(next, reason);
    }
    return true;
  }

  (double, double) _size(double w, double h, int sw, int sh, double? ratio) {
    if (ratio != null) {
      final max = math.min(sw.toDouble(), sh * ratio),
          min = math.min(
            max,
            math.max(
              max / maxZoom,
              math.max(minWidth.toDouble(), minHeight * ratio),
            ),
          );
      w = w.clamp(min, max);
      return (w, w / ratio);
    }
    return (
      w.clamp(
        math.min(sw.toDouble(), math.max(minWidth.toDouble(), sw / maxZoom)),
        sw.toDouble(),
      ),
      h.clamp(
        math.min(sh.toDouble(), math.max(minHeight.toDouble(), sh / maxZoom)),
        sh.toDouble(),
      ),
    );
  }

  String valueText(CropHandle handle, [CropValue? preview]) {
    final v = preview ?? value, size = '${v.width} by ${v.height} pixels';
    return handle == CropHandle.move ? '$size, at ${v.x}, ${v.y}' : size;
  }

  (int, int, int) handleRange(CropHandle h) {
    final v = value;
    if (h == CropHandle.move) return (0, v.x, shownWidth - v.width);
    final minimum = _size(0, 0, shownWidth, shownHeight, aspect);
    return h.vertical
        ? (minimum.$2.ceil(), v.height, shownHeight)
        : (minimum.$1.ceil(), v.width, shownWidth);
  }

  /// Returns whether the control handles the key, including at movement limits.
  bool key(
    CropHandle handle,
    String key, {
    double scale = 1,
    bool shift = false,
  }) {
    if (disabled || crop == null) return false;
    if (key == 'r' || key == 'R') {
      rotate(clockwise: !shift);
      return true;
    }
    if (const ['+', '=', '-', '_'].contains(key)) {
      setZoom(latestZoom * (key == '+' || key == '=' ? 1.25 : .8));
      return true;
    }
    final step =
        (shift ? 10.0 : 1.0) *
        math.max(1, scale.isFinite && scale > 0 ? (1 / scale).round() : 1);
    final delta = switch (key) {
      'ArrowLeft' when !handle.vertical => (-step, 0.0),
      'ArrowRight' when !handle.vertical => (step, 0.0),
      'ArrowUp' when !handle.horizontal => (0.0, -step),
      'ArrowDown' when !handle.horizontal => (0.0, step),
      _ => null,
    };
    if (delta == null) return false;
    adjust(handle, delta.$1, delta.$2);
    return true;
  }

  bool adjust(
    CropHandle handle,
    double dx,
    double dy, {
    bool keepRatio = false,
    CropReason reason = CropReason.key,
  }) {
    return _write(
      adjusted(
        handle,
        dx,
        dy,
        keepRatio: keepRatio,
        from: reason == CropReason.drag ? _start : null,
      ),
      reason,
    );
  }

  CropValue adjusted(
    CropHandle handle,
    double dx,
    double dy, {
    bool keepRatio = false,
    CropValue? from,
  }) {
    final v = from ?? _latest.value, sw = _shownWidth(v), sh = _shownHeight(v);
    if (handle == CropHandle.move) {
      return _rect(
        v.x + dx,
        v.y + dy,
        v.width.toDouble(),
        v.height.toDouble(),
        v.rotation,
        v.flipX,
        v.flipY,
      );
    }
    final left = handle.name.contains('w'),
        right = handle.name.contains('e'),
        top = handle.name.contains('n'),
        bottom = handle.name.contains('s');
    final ratio = aspect ?? (keepRatio ? v.width / v.height : null);
    var w =
            v.width +
            (left
                ? -dx
                : right
                ? dx
                : 0.0),
        h =
            v.height +
            (top
                ? -dy
                : bottom
                ? dy
                : 0.0);
    if (ratio != null &&
        (!left && !right ||
            (top || bottom) &&
                (w / v.width - 1).abs() < (h / v.height - 1).abs())) {
      w = h * ratio;
    }
    final availableW = left
        ? v.x + v.width
        : right
        ? sw - v.x
        : math.min(2 * v.x + v.width, 2 * (sw - v.x) - v.width);
    final availableH = top
        ? v.y + v.height
        : bottom
        ? sh - v.y
        : math.min(2 * v.y + v.height, 2 * (sh - v.y) - v.height);
    final (requestedW, requestedH) = _size(w, h, sw, sh, ratio);
    final nw = ratio == null
        ? math.min(requestedW, availableW.toDouble())
        : math.min(
            requestedW,
            math.min(availableW.toDouble(), availableH * ratio),
          );
    final nh = ratio == null
        ? math.min(requestedH, availableH.toDouble())
        : nw / ratio;
    final x = left
        ? v.x + v.width - nw
        : right
        ? v.x.toDouble()
        : v.x + (v.width - nw) / 2;
    final y = top
        ? v.y + v.height - nh
        : bottom
        ? v.y.toDouble()
        : v.y + (v.height - nh) / 2;
    return _rect(x, y, nw, nh, v.rotation, v.flipX, v.flipY);
  }

  void abandonZoom({CropReason? reason}) {
    if (reason != null && reason != _zoomReason) return;
    _zoomReason = null;
    _zoomStart = _zoomAccepted = null;
  }

  void finishZoom({CropReason reason = CropReason.zoom}) {
    if (_zoomReason != reason) return;
    final next = _zoomAccepted, initial = _zoomStart;
    abandonZoom();
    if (next != null && next != initial) onCommit?.call(next, reason);
  }

  bool setZoom(
    double scale, {
    double? x,
    double? y,
    bool continuous = false,
    CropReason reason = CropReason.zoom,
  }) {
    if (!scale.isFinite || disabled || crop == null) return false;
    if (_zoomReason case final pending? when !continuous || pending != reason) {
      finishZoom(reason: pending);
      if (crop == null) return false;
    }
    if (continuous) {
      _zoomStart ??= _latest.value;
      _zoomReason = reason;
    }
    final v = _latest.value, sw = _shownWidth(v), sh = _shownHeight(v);
    final r = aspect ?? v.width / v.height,
        full = math.min(sw.toDouble(), sh * r);
    final (w, h) = _size(full / scale.clamp(1, maxZoom), 0, sw, sh, r);
    final cx = x ?? v.x + v.width / 2, cy = y ?? v.y + v.height / 2;
    return _write(
      _rect(
        cx - (cx - v.x) * w / v.width,
        cy - (cy - v.y) * h / v.height,
        w,
        h,
        v.rotation,
        v.flipX,
        v.flipY,
      ),
      reason,
      zoomInput: continuous,
    );
  }

  bool rotate({bool clockwise = true}) {
    final v = _latest.value, sw = _shownWidth(v), sh = _shownHeight(v);
    final angle = (v.rotation + (clockwise ? 90 : 270)) % 360;
    final x = clockwise ? sh - v.y - v.height : v.y,
        y = clockwise ? v.x : sw - v.x - v.width;
    double w = v.height.toDouble(), h = v.width.toDouble();
    if (aspect case final ratio?) {
      final full = math.min(sh.toDouble(), sw * ratio);
      (w, h) = _size(full / _zoomOf(v), 0, sh, sw, ratio);
    }
    return _write(
      _rect(
        x + (v.height - w) / 2,
        y + (v.width - h) / 2,
        w,
        h,
        angle,
        v.flipY,
        v.flipX,
      ),
      CropReason.rotate,
    );
  }

  bool flip({bool horizontal = true}) {
    final v = _latest.value;
    return _write(
      _rect(
        (horizontal ? _shownWidth(v) - v.x - v.width : v.x).toDouble(),
        (horizontal ? v.y : _shownHeight(v) - v.y - v.height).toDouble(),
        v.width.toDouble(),
        v.height.toDouble(),
        v.rotation,
        horizontal ? !v.flipX : v.flipX,
        horizontal ? v.flipY : !v.flipY,
      ),
      CropReason.flip,
    );
  }

  double get viewportRatio =>
      frame ? value.width / value.height : shownWidth / shownHeight;
  ({double x, double y, double w, double h}) get selectionBox => frame
      ? (x: 0.0, y: 0.0, w: 1.0, h: 1.0)
      : (
          x: value.x / shownWidth,
          y: value.y / shownHeight,
          w: value.width / shownWidth,
          h: value.height / shownHeight,
        );
  ({double x, double y, double w, double h}) get imageBox => frame
      ? (
          x: -value.x / value.width,
          y: -value.y / value.height,
          w: shownWidth / value.width,
          h: shownHeight / value.height,
        )
      : (x: 0.0, y: 0.0, w: 1.0, h: 1.0);
  bool setCrop(CropValue next) => _write(_bounded(next), CropReason.imperative);

  void bindObservation(
    ValueObservationBinding<Object?> binding,
    ObservationRegistry? registry, {
    required String label,
  }) {
    binding.bind(
      registry,
      this,
      component: 'image-cropper',
      key: 'crop',
      action: 'setCrop',
      label: label,
      locked: () => disabled || crop == null,
      read: () => crop == null
          ? null
          : {
              'x': value.x,
              'y': value.y,
              'width': value.width,
              'height': value.height,
              'rotation': value.rotation,
              'flipX': value.flipX,
              'flipY': value.flipY,
            },
      write: writeAgentCrop,
      extraActions: agentActions,
      reads: () => {'zoom': () => zoom},
    );
  }

  /// Applies an agent's crop object: pixel x, y, width and height, with
  /// optional rotation, flipX and flipY.
  bool writeAgentCrop(Object? json) {
    if (json is! Map) return false;
    for (final field in ['x', 'y', 'width', 'height']) {
      final n = json[field];
      if (n is! num || !n.isFinite) return false;
    }
    final angle = json['rotation'] ?? 0,
        flipX = json['flipX'] ?? false,
        flipY = json['flipY'] ?? false;
    if (!const [0, 90, 180, 270].contains(angle) ||
        flipX is! bool ||
        flipY is! bool) {
      return false;
    }
    int pixel(String name) => (json[name] as num).round();
    final next = _bounded((
      x: pixel('x'),
      y: pixel('y'),
      width: pixel('width'),
      height: pixel('height'),
      rotation: (angle as num).toInt(),
      flipX: flipX,
      flipY: flipY,
    ));
    return crop == next || setCrop(next) && crop == next;
  }

  /// The agent actions of the observed cropper: setCrop, rotate, flip and
  /// setZoom.
  Map<String, AgentMethod> agentActions() => {
    'setCrop': (args) => args.length == 1 && writeAgentCrop(args.single),
    'rotate': (args) {
      if (args.length > 1 ||
          args.isNotEmpty && !const [1, -1].contains(args.single)) {
        return false;
      }
      final before = crop;
      return rotate(clockwise: args.isEmpty || args.single == 1) &&
          before != crop;
    },
    'flip': (args) {
      if (args.length > 1 ||
          args.isNotEmpty &&
              !const ['vertical', 'horizontal'].contains(args.single)) {
        return false;
      }
      final before = crop;
      return flip(horizontal: args.isEmpty || args.single == 'horizontal') &&
          before != crop;
    },
    'setZoom': (args) {
      if (args.length != 1 || args.single is! num) return false;
      final before = crop;
      return setZoom((args.single as num).toDouble()) && before != crop;
    },
  };

  bool reset() => _write(_initial, CropReason.reset);
  void sync(CropValue next) {
    _cropRequest.sync(() {
      _latest.clear();
      if (controlled) _ownerCrop = next;
      if (status != CropLoadStatus.loaded) return;
      _value = _bounded(next);
      _hasCrop = true;
      notifyListeners();
    });
  }

  CropValue _bounded(CropValue next) {
    if (next.rotation % 90 != 0 || next.rotation < 0 || next.rotation > 270) {
      throw ArgumentError.value(next.rotation);
    }
    final sw = next.rotation % 180 == 0 ? width : height,
        sh = next.rotation % 180 == 0 ? height : width;
    // An off-ratio crop takes the shorter side at the ratio. A crop within a
    // pixel of the ratio keeps its size, so setting a rounded crop back
    // changes nothing.
    final ratio = aspect;
    final onRatio =
        ratio == null || (next.width / ratio - next.height).abs() <= 1;
    var (w, h) = _size(
      onRatio
          ? next.width.toDouble()
          : math.min(next.width.toDouble(), next.height * ratio),
      next.height.toDouble(),
      sw,
      sh,
      ratio,
    );
    if (ratio != null && onRatio && w == next.width) h = next.height.toDouble();
    return _rect(
      next.x.toDouble(),
      next.y.toDouble(),
      w,
      h,
      next.rotation,
      next.flipX,
      next.flipY,
    );
  }

  /// The crop of the image in [bytes] as a PNG, like [exportImage] writes it.
  Uint8List cropPng(Uint8List bytes, {bool? circle}) =>
      exportImage(bytes, circle: circle).bytes;

  /// The crop of the image in [bytes], encoded as [type].
  ///
  /// Keeps the image's color profile. Its other metadata, like the location,
  /// camera and time a photo was taken, is left out.
  ({Uint8List bytes, String type, String name}) exportImage(
    Uint8List bytes, {
    bool? circle,
    String type = 'image/png',
    double? quality,
    int? outputWidth,
    int? outputHeight,
    String? name,
    String sourceName = 'image',
  }) {
    if (this.crop == null) throw StateError("No loaded crop to export.");
    if (quality != null && (!quality.isFinite || quality < 0 || quality > 1)) {
      throw ArgumentError.value(quality, 'quality');
    }
    final decoder = img.findDecoderForData(bytes);
    // Compare the size in the header first, so an image that can't match isn't
    // decoded. EXIF orientation may swap the sides, and icons have no size here.
    final info = decoder?.startDecode(bytes);
    if (info != null &&
        info.width > 0 &&
        info.height > 0 &&
        (info.width != width || info.height != height) &&
        (info.width != height || info.height != width)) {
      throw ArgumentError('Image dimensions differ from crop geometry');
    }
    final decoded = decoder?.decode(bytes);
    if (decoded == null) throw const FormatException('Unsupported image');
    var source = img.bakeOrientation(decoded);
    if (source.width != width || source.height != height) {
      throw ArgumentError('Image dimensions differ from crop geometry');
    }
    final v = value;
    if (v.rotation != 0) source = img.copyRotate(source, angle: v.rotation);
    if (v.flipX) source = img.flipHorizontal(source);
    if (v.flipY) source = img.flipVertical(source);
    var crop = img.copyCrop(
      source,
      x: v.x,
      y: v.y,
      width: v.width,
      height: v.height,
    );
    // Independent pixel rounding can leave a single transparent edge pixel.
    if (crop.width != v.width || crop.height != v.height) {
      crop = img.compositeImage(
        img.Image(width: v.width, height: v.height, numChannels: 4),
        crop,
      );
    }
    final w = math.max(
      1,
      outputWidth ??
          (outputHeight == null
              ? v.width
              : (outputHeight * v.width / v.height).round()),
    );
    final h = math.max(1, outputHeight ?? (w * v.height / v.width).round());
    if (w != crop.width || h != crop.height) {
      crop = img.copyResize(
        crop,
        width: w,
        height: h,
        interpolation: img.Interpolation.linear,
      );
    }
    if (circle ?? this.circle) {
      crop = crop.convert(numChannels: 4);
      for (final p in crop) {
        final x = (p.x + .5) / crop.width * 2 - 1,
            y = (p.y + .5) / crop.height * 2 - 1;
        if (x * x + y * y > 1) p.a = 0;
      }
    }
    final jpeg = type == 'image/jpeg';
    if (jpeg && crop.hasAlpha) {
      final opaque = img.Image(width: crop.width, height: crop.height);
      for (final p in crop) {
        opaque.setPixelRgb(
          p.x,
          p.y,
          (p.rNormalized * p.aNormalized * 255).round(),
          (p.gNormalized * p.aNormalized * 255).round(),
          (p.bNormalized * p.aNormalized * 255).round(),
        );
      }
      crop = opaque;
    }
    final profile = _exportProfile(decoded, crop, jpeg: jpeg);
    for (final frame in crop.frames) {
      frame
        ..exif = img.ExifData()
        ..textData = null
        ..iccProfile = profile;
    }
    final extension = jpeg ? 'jpg' : 'png';
    final stem = sourceName.replaceFirst(RegExp(r'\.[^.]+$'), '');
    return (
      bytes: jpeg
          ? img.encodeJpg(crop, quality: ((quality ?? .92) * 100).round())
          : img.encodePng(crop),
      type: jpeg ? 'image/jpeg' : 'image/png',
      name: name ?? '$stem.$extension',
    );
  }
}

/// The color profile of [source] when it describes the pixels [output] encodes.
img.IccProfile? _exportProfile(
  img.Image source,
  img.Image output, {
  required bool jpeg,
}) {
  final Uint8List data;
  try {
    final profile = source.iccProfile?.clone().decompressed();
    if (profile == null || profile.length < 128) return null;
    data = profile;
  } on img.ImageException {
    return null;
  }
  final gray = !jpeg && !output.hasPalette && output.numChannels < 3;
  // An ICC header names the profile's color space at byte 16.
  final space = String.fromCharCodes(data, 16, 20);
  return space == (gray ? 'GRAY' : 'RGB ')
      ? img.IccProfile('ICC profile', img.IccProfileCompression.none, data)
      : null;
}

/// Frame-wheel input uses the visible crop to keep the point under the cursor fixed.
class CropWheelGesture {
  Timer? _timer;
  ImageCropperController? _owner;
  bool update(
    ImageCropperController controller,
    double delta,
    double x,
    double y,
  ) {
    if (!controller.frame ||
        controller.disabled ||
        controller.crop == null ||
        !delta.isFinite ||
        !x.isFinite ||
        !y.isFinite) {
      return false;
    }
    if (_owner != controller) _owner?.abandonZoom(reason: CropReason.wheel);
    _owner = controller;
    final v = controller.latestValue;
    controller.setZoom(
      controller.latestZoom * math.exp(-delta.clamp(-50, 50) * .01),
      x: v.x + x.clamp(0.0, 1.0) * v.width,
      y: v.y + y.clamp(0.0, 1.0) * v.height,
      continuous: true,
      reason: CropReason.wheel,
    );
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 300), () {
      _owner = null;
      controller.finishZoom(reason: CropReason.wheel);
    });
    return true;
  }

  void dispose() {
    _timer?.cancel();
    _owner?.abandonZoom(reason: CropReason.wheel);
    _owner = null;
  }
}
