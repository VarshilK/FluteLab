import 'dart:math' as math;
import 'dart:typed_data';

/// One pitch measurement. [time] is the centre of the analysed window, in
/// seconds since the microphone started. [hz] is null when no clear note was
/// heard.
class PitchReading {
  const PitchReading({required this.time, required this.hz, required this.db});

  final double time;
  final double? hz;
  final double db;
}

/// Turns 16-bit mono PCM into pitch readings with the McLeod pitch method.
class PitchTracker {
  PitchTracker({this.sampleRate = 44100}) {
    // High-pass biquad at 150 Hz: removes rumble below the flute's range.
    final w = 2 * math.pi * 150 / sampleRate;
    final alpha = math.sin(w) / (2 * 0.7071);
    final a0 = 1 + alpha;
    _b0 = (1 + math.cos(w)) / 2 / a0;
    _b1 = -(1 + math.cos(w)) / a0;
    _a1 = -2 * math.cos(w) / a0;
    _a2 = (1 - alpha) / a0;
  }

  static const window = 2048;
  static const hop = 512;

  /// Lag used to refine the estimate; see [_refine].
  static const refineLag = 1000;

  static const _minClarity = 0.85;
  static const _minDb = -55.0;
  static const _minHz = 230.0;
  static const _maxHz = 2500.0;

  final int sampleRate;
  late final double _b0, _b1, _a1, _a2;
  double _x1 = 0, _x2 = 0, _y1 = 0, _y2 = 0;

  final _buffer = Float64List(window);
  int _filled = 0;
  int _consumed = 0;
  int? _oddByte;

  /// Adds little-endian PCM bytes and returns any new readings.
  List<PitchReading> addBytes(Uint8List bytes) {
    final out = <PitchReading>[];
    var i = 0;
    if (_oddByte != null && bytes.isNotEmpty) {
      _addSample(_toSample(_oddByte!, bytes[0]), out);
      _oddByte = null;
      i = 1;
    }
    for (; i + 1 < bytes.length; i += 2) {
      _addSample(_toSample(bytes[i], bytes[i + 1]), out);
    }
    if (i < bytes.length) _oddByte = bytes[i];
    return out;
  }

  static double _toSample(int lo, int hi) {
    final v = (hi << 8) | lo;
    return (v >= 32768 ? v - 65536 : v) / 32768;
  }

  void _addSample(double x, List<PitchReading> out) {
    final y = _b0 * x + _b1 * _x1 + _b0 * _x2 - _a1 * _y1 - _a2 * _y2;
    _x2 = _x1;
    _x1 = x;
    _y2 = _y1;
    _y1 = y;
    _buffer[_filled++] = y;
    _consumed++;
    if (_filled < window) return;
    out.add(_analyse());
    _buffer.setRange(0, window - hop, _buffer, hop);
    _filled = window - hop;
  }

  PitchReading _analyse() {
    final time = (_consumed - window / 2) / sampleRate;
    var energy = 0.0;
    for (final v in _buffer) {
      energy += v * v;
    }
    final db = 10 * math.log(energy / window + 1e-12) / math.ln10;
    if (db < _minDb) return PitchReading(time: time, hz: null, db: db);

    final maxLag = (sampleRate / _minHz).ceil();
    final minLag = (sampleRate / _maxHz).floor();
    final nsdf = Float64List(maxLag + 2);
    nsdf[0] = 1;
    var m = 2 * energy;
    for (var lag = 1; lag <= maxLag + 1; lag++) {
      final a = _buffer[lag - 1];
      final b = _buffer[window - lag];
      m -= a * a + b * b;
      nsdf[lag] = m <= 0 ? 0 : 2 * _correlate(lag) / m;
    }

    // The best peak in each positive region after the first zero crossing.
    final peaks = <int>[];
    var lag = 1;
    while (lag <= maxLag && nsdf[lag] > 0) {
      lag++;
    }
    var best = -1;
    for (; lag <= maxLag; lag++) {
      if (nsdf[lag] <= 0) {
        if (best > 0) peaks.add(best);
        best = -1;
      } else if (nsdf[lag] >= nsdf[lag - 1] &&
          nsdf[lag] >= nsdf[lag + 1] &&
          (best < 0 || nsdf[lag] > nsdf[best])) {
        best = lag;
      }
    }
    if (best > 0) peaks.add(best);
    peaks.removeWhere((p) => p < minLag);
    if (peaks.isEmpty) return PitchReading(time: time, hz: null, db: db);

    final top = peaks.map((p) => nsdf[p]).reduce(math.max);
    if (top < _minClarity) return PitchReading(time: time, hz: null, db: db);
    final chosen = peaks.firstWhere((p) => nsdf[p] >= 0.93 * top);
    final period =
        chosen + _vertex(nsdf[chosen - 1], nsdf[chosen], nsdf[chosen + 1]);
    return PitchReading(time: time, hz: sampleRate / _refine(period), db: db);
  }

  double _correlate(int lag) {
    var sum = 0.0;
    for (var i = 0; i < window - lag; i++) {
      sum += _buffer[i] * _buffer[i + lag];
    }
    return sum;
  }

  /// Average product with the ends faded out. Without the fade, the result
  /// depends on where in its cycle the note is cut off.
  double _smoothCorrelate(int lag) {
    final n = window - lag;
    var sum = 0.0, weights = 0.0;
    for (var i = 0; i < n; i++) {
      final w = (i + 0.5) * (n - i - 0.5);
      sum += w * _buffer[i] * _buffer[i + lag];
      weights += w;
    }
    return sum / weights;
  }

  /// At high C one period is only 21 samples, so a tiny error is many cents.
  /// Measuring across many periods divides that error by their number. Going up
  /// in stages keeps each search close to the right peak.
  double _refine(double period) {
    final most = (refineLag / period).floor();
    var result = period;
    for (final k in {math.min(4, most), math.min(14, most), most}) {
      if (k < 2) continue;
      final centre = (k * result).round();
      final values = [
        for (var lag = centre - 3; lag <= centre + 3; lag++)
          _smoothCorrelate(lag),
      ];
      var at = 1;
      for (var i = 2; i <= 5; i++) {
        if (values[i] > values[at]) at = i;
      }
      final (left, top, right) = (values[at - 1], values[at], values[at + 1]);
      if (top <= 0 || top < left || top < right) break;
      result = (centre - 3 + at + _vertex(left, top, right)) / k;
    }
    return result;
  }

  static double _vertex(double l, double c, double r) {
    final d = l - 2 * c + r;
    return d == 0 ? 0 : (0.5 * (l - r) / d).clamp(-0.5, 0.5);
  }
}

/// Fractional MIDI note number; 69 is A4.
double hzToMidi(double hz, {double a4 = 440}) =>
    69 + 12 * math.log(hz / a4) / math.ln2;

double midiToHz(num midi, {double a4 = 440}) =>
    a4 * math.pow(2, (midi - 69) / 12);

const _sharpNames = [
  'C', 'C♯', 'D', 'D♯', 'E', 'F', 'F♯', 'G', 'G♯', 'A', 'A♯', 'B', //
];

const _flatNames = [
  'C', 'D♭', 'D', 'E♭', 'E', 'F', 'G♭', 'G', 'A♭', 'A', 'B♭', 'B', //
];

String midiName(int midi, {bool flats = false}) =>
    '${(flats ? _flatNames : _sharpNames)[midi % 12]}${midi ~/ 12 - 1}';

double median(Iterable<double> values) {
  final s = values.toList()..sort();
  final n = s.length;
  return n.isOdd ? s[n ~/ 2] : (s[n ~/ 2 - 1] + s[n ~/ 2]) / 2;
}
