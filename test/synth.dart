import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutelab/audio/pitch.dart';

const rate = 44100;

/// A flute-like sound: a few harmonics plus breath noise.
class Synth {
  final samples = <double>[];
  final _random = math.Random(1);
  double _phase = 0;

  double get seconds => samples.length / rate;

  void silence(double seconds) => _add(seconds, (_) => null, (_) => 0);

  void tone(
    double hz,
    double seconds, {
    double vibratoHz = 0,
    double cents = 0,
    double loudnessDb = 0,
    double level = 0.2,
  }) => _add(
    seconds,
    (t) =>
        hz * math.pow(2, cents * math.sin(2 * math.pi * vibratoHz * t) / 1200),
    (t) =>
        level *
        math.pow(10, loudnessDb * math.sin(2 * math.pi * vibratoHz * t) / 20),
  );

  void _add(
    double seconds,
    double? Function(double) hz,
    double Function(double) level,
  ) {
    final n = (seconds * rate).round();
    for (var i = 0; i < n; i++) {
      final t = i / rate;
      final f = hz(t);
      var v = (_random.nextDouble() - 0.5) * 0.002;
      if (f != null) {
        _phase += 2 * math.pi * f / rate;
        final edge = math.min(1.0, math.min(i, n - i) / (0.015 * rate));
        v +=
            level(t) *
            edge *
            (math.sin(_phase) +
                0.6 * math.sin(2 * _phase) +
                0.25 * math.sin(3 * _phase) +
                (_random.nextDouble() - 0.5) * 0.1);
      }
      samples.add(v);
    }
  }

  Uint8List get bytes {
    final data = ByteData(samples.length * 2);
    for (var i = 0; i < samples.length; i++) {
      data.setInt16(
        i * 2,
        (samples[i].clamp(-1, 1) * 32767).round(),
        Endian.little,
      );
    }
    return data.buffer.asUint8List();
  }

  /// Delivered in uneven pieces, as a real microphone does.
  List<PitchReading> read() {
    final tracker = PitchTracker(sampleRate: rate);
    final all = bytes, out = <PitchReading>[];
    for (var i = 0; i < all.length; i += 1537) {
      out.addAll(
        tracker.addBytes(
          Uint8List.sublistView(all, i, math.min(i + 1537, all.length)),
        ),
      );
    }
    return out;
  }
}
