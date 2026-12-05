import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Port of upstream test/gesture/golden.test.ts with its harness
/// test/gesture/replay.ts: 24 gestures on iOS 26.5 system sheets, recorded
/// frame by frame in the simulator, replayed through [DrawerController] with
/// the default (iOS) [DrawerPhysics]. UIKit's median tracking lag on those
/// recordings was 31ms.
const lag = 31.25;

typedef Golden = Map<String, dynamic>;

double interpolate(List<double> xs, List<double> ys, double x) {
  if (x <= xs.first) return ys.first;
  if (x >= xs.last) return ys.last;
  var low = 0, high = xs.length - 1;
  while (high - low > 1) {
    final middle = (low + high) >> 1;
    if (xs[middle] <= x) {
      low = middle;
    } else {
      high = middle;
    }
  }
  final span = xs[high] - xs[low];
  return span > 0
      ? ys[low] + (ys[high] - ys[low]) * (x - xs[low]) / span
      : ys[low];
}

int nearestIndex(List<double> candidates, double value) {
  var best = 0;
  for (var i = 1; i < candidates.length; i++) {
    if ((candidates[i] - value).abs() < (candidates[best] - value).abs()) {
      best = i;
    }
  }
  return best;
}

double _number(Object? value) => (value as num).toDouble();

/// Replays a golden's finger path through the controller and samples the
/// sheet at the golden's frame times. Each frame shows the finger as it was
/// `lag` ms earlier, and the lift starts the settle on time from wherever the
/// sheet was shown, as UIKit does.
({List<double> sheet, String? snapPoint}) replayGolden(
  Golden golden,
  DrawerPhysics physics, [
  double lag = 0,
]) {
  final geometry = golden['geometry'] as Map<String, dynamic>;
  final dimension = _number(geometry['dimension']);
  final snapPoints = [
    for (final point in geometry['snapPoints'] as List)
      (id: point['id'] as String, extent: _number(point['extent'])),
  ];
  final points = [for (final p in snapPoints) DrawerSnap.pixels(p.extent)];
  final start = _number((golden['start'] as Map)['extent']);
  final controller = DrawerController<void, void>(
    points: points,
    initial:
        points[nearestIndex([for (final p in snapPoints) p.extent], start)],
    dismissible: geometry['dismissible'] as bool,
    physics: physics,
  )..measure(dimension, dimension);
  controller.open();

  final finger = [
    for (final sample in golden['finger'] as List)
      (
        t: _number(sample['t']),
        y: _number(sample['y']),
        phase: sample['phase'] as String,
      ),
  ];
  final down = finger.first;
  final lift = finger.firstWhere(
    (sample) => sample.phase == 'up',
    orElse: () => finger.last,
  );
  // Drivers feed the tracker moves only; the lift repeats the last position.
  final tracker = PointerVelocity(horizon: physics.velocityHorizon);
  for (final sample in finger) {
    if (sample.phase != 'up') tracker.add(sample.t, sample.y);
  }
  final releaseVelocity = tracker.velocity(lift.t);
  final fingerTimes = [for (final s in finger) s.t];
  final fingerYs = [for (final s in finger) s.y];
  double fingerAt(double t) => interpolate(fingerTimes, fingerYs, t);

  DrawerHandleDrag? handle;
  var phase = 'before';
  final sheet = <double>[];
  for (final frame in golden['sheet'] as List) {
    final t = _number(frame['t']);
    if (phase == 'before' && t - lag >= down.t) {
      handle = controller.beginHandleDrag(0, down.y, down.t);
      phase = 'touching';
    }
    if (phase == 'touching' && t >= lift.t) {
      handle?.move(0, fingerAt(lift.t - lag), lift.t);
      // The release velocity comes from the unlagged finger samples.
      controller.endDrag(velocity: releaseVelocity);
      phase = 'released';
    }
    if (phase == 'touching') handle?.move(0, fingerAt(t - lag), t);
    final motion = controller.motion;
    sheet.add(
      phase == 'released' &&
              motion != null &&
              t - lift.t < motion.duration.inMilliseconds
          ? motion.position(math.max(0, t - lift.t))
          : controller.isOpen
          ? controller.extent
          : 0,
    );
  }
  final resting = controller.isOpen ? points.indexOf(controller.snap) : -1;
  return (sheet: sheet, snapPoint: resting < 0 ? null : snapPoints[resting].id);
}

/// Pointwise error between two paths sampled at the same times.
({double maxError, double rmsError}) compareTrajectories(
  List<double> expected,
  List<double> actual,
) {
  final count = math.min(expected.length, actual.length);
  var maxError = 0.0, sumOfSquares = 0.0;
  for (var i = 0; i < count; i++) {
    final error = (expected[i] - actual[i]).abs();
    maxError = math.max(maxError, error);
    sumOfSquares += error * error;
  }
  return (
    maxError: maxError,
    rmsError: count > 0 ? math.sqrt(sumOfSquares / count) : 0,
  );
}

void main() {
  final directory = Directory('test/upstream/gesture_goldens');
  final files =
      directory
          .listSync()
          .whereType<File>()
          .where((file) => file.path.endsWith('.json'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  final goldens = [
    for (final file in files) jsonDecode(file.readAsStringSync()) as Golden,
  ];
  final results = [
    for (final golden in goldens)
      () {
        final replayed = replayGolden(golden, const DrawerPhysics(), lag);
        final outcome = (golden['outcome'] as Map)['snapPoint'] as String?;
        return (
          name: golden['name'] as String,
          isSameOutcome: replayed.snapPoint == outcome,
          error: compareTrajectories([
            for (final frame in golden['sheet'] as List)
              _number(frame['extent']),
          ], replayed.sheet),
        );
      }(),
  ];

  group('golden replay against UIKit', () {
    test('there are 24 recorded gestures', () {
      expect(goldens, hasLength(24));
    });

    test(
      'the iOS preset rests where UIKit rested for at least 22 of 24 gestures',
      () {
        final agreeing = results.where((r) => r.isSameOutcome);
        expect(
          agreeing.length,
          greaterThanOrEqualTo(22),
          reason: results
              .where((r) => !r.isSameOutcome)
              .map((r) => r.name)
              .join(', '),
        );
      },
    );

    test('the median path error is under 15px', () {
      final errors = [for (final r in results) r.error.rmsError]..sort();
      expect(errors[errors.length ~/ 2], lessThan(15));
    });
  });
}
