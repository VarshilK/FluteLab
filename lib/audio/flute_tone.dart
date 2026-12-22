import 'dart:math' as math;
import 'dart:typed_data';

import 'pitch.dart' show midiToHz;
import 'wav.dart';

// Strength of each harmonic at C4 and at C7. A flute's low notes are rich and
// its high notes are nearly pure. Notes between are blended.
const _low = [1.0, 0.85, 0.5, 0.28, 0.14, 0.08, 0.04];
const _high = [1.0, 0.12, 0.04, 0.012, 0.004, 0.002, 0.001];

/// Renders a flute-like note as a WAV file: harmonics, breath noise, a soft
/// start and a light vibrato centred on the exact pitch.
Uint8List renderFluteTone(int midi, {double a4 = 440, double seconds = 2.2}) {
  const rate = wavSampleRate;
  final hz = midiToHz(midi, a4: a4);
  final height = ((midi - 60) / 36).clamp(0.0, 1.0);
  final harmonics = [
    for (var h = 0; h < _low.length; h++)
      if (hz * (h + 1) < rate * 0.45)
        _low[h] * math.pow(_high[h] / _low[h], height).toDouble(),
  ];
  final samples = Float64List((seconds * rate).round());
  final random = math.Random(1);
  var phase = 0.0, bright = 0.0, dark = 0.0, peak = 0.0;
  for (var i = 0; i < samples.length; i++) {
    final t = i / rate, left = (samples.length - 1 - i) / rate;
    final depth = ((t - 0.45) / 0.5).clamp(0.0, 1.0);
    final sway = depth * math.sin(2 * math.pi * 5 * (t - 0.45));
    phase += 2 * math.pi * hz * math.pow(2, 6 * sway / 1200) / rate;

    var tone = 0.0;
    for (var h = 0; h < harmonics.length; h++) {
      // Upper harmonics speak slightly later than the fundamental.
      final rise = 1 - math.exp(-t / (0.022 + 0.008 * h));
      tone += harmonics[h] * rise * math.sin((h + 1) * phase);
    }

    final noise = random.nextDouble() * 2 - 1;
    bright += 0.4 * (noise - bright);
    dark += 0.07 * (noise - dark);
    final breath =
        (bright - dark) * (0.03 + 0.12 * math.exp(-t / 0.05));

    final edge = math.min(1.0, math.min(t / 0.012, left / 0.18));
    samples[i] = (tone * (1 + 0.1 * sway) + breath) * edge;
    peak = math.max(peak, samples[i].abs());
  }
  for (var i = 0; i < samples.length; i++) {
    samples[i] *= 0.6 / peak;
  }
  return encodeWav(samples);
}
