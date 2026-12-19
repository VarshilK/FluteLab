import 'dart:math' as math;

/// Body points in image pixels, as the camera sees them (not mirrored).
/// Indexes follow the 33-point MediaPipe pose model.
class PoseFrame {
  const PoseFrame(this.time, this.x, this.y, this.visibility);

  final double time;
  final List<double> x, y, visibility;

  bool seen(List<int> points) =>
      points.every((p) => p < visibility.length && visibility[p] > 0.5);
}

class AngleReading {
  const AngleReading(this.time, {this.head, this.shoulders, this.flute});

  final double time;

  /// Degrees from level. Positive means the player's right side is lower.
  final double? head;
  final double? shoulders;

  /// Estimated from the mouth to the right hand. Positive means the foot end
  /// is lower. Null when the player is not in playing position.
  final double? flute;
}

const _rightEar = 8, _leftEar = 7;
const _rightShoulder = 12, _leftShoulder = 11;
const _mouth = [9, 10], _rightHand = [16, 18, 20];

AngleReading measureAngles(PoseFrame f) {
  double degrees(double rise, double run) =>
      math.atan2(rise, run) * 180 / math.pi;
  double average(List<double> v, List<int> points) =>
      points.map((p) => v[p]).reduce((a, b) => a + b) / points.length;

  // Facing the camera, the player's right is on the left of the image.
  double? tilt(int right, int left) => f.seen([right, left])
      ? degrees(f.y[right] - f.y[left], f.x[left] - f.x[right])
      : null;

  double? flute;
  if (f.seen([..._mouth, ..._rightHand, _rightShoulder, _leftShoulder])) {
    final reach = average(f.x, _mouth) - average(f.x, _rightHand);
    final drop = average(f.y, _rightHand) - average(f.y, _mouth);
    final width = (f.x[_leftShoulder] - f.x[_rightShoulder]).abs();
    // The right hand must be out to the side and near mouth height.
    if (reach > 0.5 * width && drop.abs() < reach) {
      flute = degrees(drop, reach);
    }
  }
  return AngleReading(
    f.time,
    head: tilt(_rightEar, _leftEar),
    shoulders: tilt(_rightShoulder, _leftShoulder),
    flute: flute,
  );
}

/// Judges the last three seconds, so one odd frame never causes advice.
class AngleJudge {
  static const seconds = 3.0;
  final _recent = <AngleReading>[];

  void add(AngleReading r) {
    _recent
      ..add(r)
      ..removeWhere((o) => o.time < r.time - seconds);
  }

  bool get _ready =>
      _recent.length >= 15 && _recent.last.time - _recent.first.time > 2;

  /// The median, or null when too few frames were clear.
  double? value(double? Function(AngleReading) pick) {
    final v = [for (final r in _recent) ?pick(r)]..sort();
    if (!_ready || v.length < 0.7 * _recent.length) return null;
    return v[v.length ~/ 2];
  }

  double? get head => value((r) => r.head);
  double? get shoulders => value((r) => r.shoulders);
  double? get flute => value((r) => r.flute);

  bool _mostly(double? Function(AngleReading) pick, bool Function(double) bad) {
    final v = [for (final r in _recent) ?pick(r)];
    return v.isNotEmpty && v.where(bad).length >= 0.7 * v.length;
  }

  /// One suggestion at a time. Ranges are starting points, not standards.
  String get hint {
    if (!_ready) return 'Hold your playing position for a few seconds.';
    if (head == null || shoulders == null) {
      return 'Move so your head and both shoulders are clearly visible.';
    }
    if (_mostly((r) => r.shoulders, (v) => v.abs() > 5)) {
      return shoulders! > 0
          ? 'Your right shoulder is lower. Try relaxing both to the same height.'
          : 'Your left shoulder is lower. Try relaxing both to the same height.';
    }
    if (flute == null) {
      return 'Raise your flute to playing position, with your right hand in view.';
    }
    if (_mostly((r) => r.flute, (v) => v < -5)) {
      return 'The foot end looks raised. Try lowering it slightly.';
    }
    // A lowered flute is fine when the head follows it.
    if (_mostly((r) => r.flute, (v) => v > 15) && flute! - head! > 15) {
      return 'The foot end looks low. Raise it, or let your head follow it.';
    }
    if (_mostly((r) => r.head, (v) => v.abs() > 10) &&
        (head! - flute!).abs() > 10) {
      return 'Your head is tilted away from the flute line. Try levelling it.';
    }
    return 'Looks balanced. Keep it relaxed.';
  }
}
