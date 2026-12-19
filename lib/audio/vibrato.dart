import 'dart:math' as math;

import 'pitch.dart';

enum VibratoState { listening, steady, vibrato }

class VibratoResult {
  const VibratoResult(
    this.state, {
    this.rate,
    this.cents,
    this.loudnessDb,
    this.evenness,
    this.trace = const [],
  });

  final VibratoState state;

  /// Pulses per second.
  final double? rate;

  /// Pitch swing either side of the note, in cents.
  final double? cents;

  /// Loudness swing either side of the average, in decibels.
  final double? loudnessDb;

  /// 0 to 1: how closely the pulse follows a regular wave.
  final double? evenness;

  /// Cents from the centre of the note, for drawing.
  final List<double> trace;
}

/// Analyses the last two seconds of [readings].
VibratoResult analyseVibrato(
  List<PitchReading> readings, {
  int sampleRate = 44100,
}) {
  const seconds = 2.0;
  if (readings.isEmpty) return const VibratoResult(VibratoState.listening);
  final end = readings.last.time;
  final recent = [
    for (final r in readings)
      if (r.time > end - seconds) r,
  ];
  final voiced = recent.where((r) => r.hz != null).toList();
  if (voiced.length < 2 ||
      voiced.length < 0.95 * recent.length ||
      voiced.last.time - voiced.first.time < 1.5) {
    return const VibratoResult(VibratoState.listening);
  }
  final midi = [for (final r in voiced) hzToMidi(r.hz!)];
  final centre = median(midi);
  final cents = [for (final m in midi) (m - centre) * 100];
  // More than a semitone away: the player changed notes.
  if (cents.any((c) => c.abs() > 120)) {
    return const VibratoResult(VibratoState.listening);
  }
  final times = [for (final r in voiced) r.time];
  final pitch = _fit(times, cents);
  final loud = _fit(times, [for (final r in voiced) r.db]);

  // The analysis window smooths fast changes; undo that.
  double sinc(double x) => x == 0 ? 1 : math.sin(x) / x;
  double dip(double f, int n) => sinc(math.pi * f * n / sampleRate);
  const lag = PitchTracker.refineLag;
  // The pitch average is faded at its ends, so it smooths a little less.
  final x = math.pi * pitch.rate * (PitchTracker.window - lag) / sampleRate;
  final pitchSwing = pitch.size / (dip(pitch.rate, lag) * (1 - x * x / 10));
  final loudSwing = loud.size / dip(loud.rate, PitchTracker.window);

  final pitchOk = pitchSwing >= 5 && pitch.regularity >= 0.5;
  final loudOk = loudSwing >= 1 && loud.regularity >= 0.5;
  if (!pitchOk && !loudOk) {
    return VibratoResult(VibratoState.steady, trace: cents);
  }
  final main = pitchOk ? pitch : loud;
  return VibratoResult(
    VibratoState.vibrato,
    rate: main.rate,
    cents: pitchOk ? pitchSwing : 0,
    loudnessDb: loudOk ? loudSwing : 0,
    evenness: main.regularity,
    trace: cents,
  );
}

/// Strongest regular wave between 3 and 9 Hz after removing slow drift.
({double rate, double size, double regularity}) _fit(
  List<double> t,
  List<double> raw,
) {
  final n = t.length;
  final mt = t.reduce((a, b) => a + b) / n;
  final mx = raw.reduce((a, b) => a + b) / n;
  var sxy = 0.0, sxx = 0.0;
  for (var i = 0; i < n; i++) {
    sxy += (t[i] - mt) * (raw[i] - mx);
    sxx += (t[i] - mt) * (t[i] - mt);
  }
  final slope = sxy / sxx;
  final x = [for (var i = 0; i < n; i++) raw[i] - mx - slope * (t[i] - mt)];
  final span = t.last - t.first;
  final w = [
    for (final v in t) 0.5 - 0.5 * math.cos(2 * math.pi * (v - t.first) / span),
  ];
  final total = w.reduce((a, b) => a + b);

  var rate = 0.0, size = 0.0, re = 0.0, im = 0.0;
  for (var f = 3.0; f <= 9.0; f += 0.05) {
    var c = 0.0, s = 0.0;
    for (var i = 0; i < n; i++) {
      final a = 2 * math.pi * f * (t[i] - mt);
      c += w[i] * x[i] * math.cos(a);
      s += w[i] * x[i] * math.sin(a);
    }
    final amp = 2 * math.sqrt(c * c + s * s) / total;
    if (amp > size) {
      (rate, size, re, im) = (f, amp, 2 * c / total, 2 * s / total);
    }
  }
  var power = 0.0, rest = 0.0;
  for (var i = 0; i < n; i++) {
    final a = 2 * math.pi * rate * (t[i] - mt);
    final model = re * math.cos(a) + im * math.sin(a);
    power += w[i] * x[i] * x[i];
    rest += w[i] * (x[i] - model) * (x[i] - model);
  }
  final regularity = power < 1e-9 ? 0.0 : (1 - rest / power).clamp(0.0, 1.0);
  return (rate: rate, size: size, regularity: regularity);
}
