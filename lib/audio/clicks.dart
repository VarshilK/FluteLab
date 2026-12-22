import 'dart:math' as math;
import 'dart:typed_data';

import 'pitch.dart' show median;
import 'wav.dart';

const clickSampleRate = wavSampleRate;

enum ClickSound {
  click('Click'),
  wood('Woodblock'),
  beep('Beep'),
  cowbell('Cowbell');

  const ClickSound(this.label);
  final String label;

  double get _seconds => this == beep ? 0.07 : 0.1;

  /// The sound [t] seconds after the beat, between -1 and 1.
  double _at(double t, bool accent) {
    double wave(double hz) => math.sin(2 * math.pi * hz * t);
    final raw = switch (this) {
      click => wave(accent ? 1760 : 1175) * math.exp(-t * 70),
      wood =>
        (wave(accent ? 1250 : 900) + 0.5 * wave(accent ? 3390 : 2440)) *
            math.exp(-t * 65),
      beep => wave(accent ? 2093 : 1568),
      cowbell =>
        (wave(accent ? 845 : 587) + 0.8 * wave(accent ? 1268 : 881)) *
            math.exp(-t * 35),
    };
    // Rounding off the peaks makes the sound fuller, and so much louder,
    // without going over the limit.
    final fade = math.min(1.0, (_seconds - t) / 0.008);
    return _tanh(4 * raw) * fade * (accent ? 1 : 0.7);
  }
}

double _tanh(double x) {
  final e = math.exp(2 * x);
  return (e - 1) / (e + 1);
}

/// Renders [beats] metronome clicks as a WAV file. Because beats are placed by
/// sample, looping the file keeps exact time. The first beat of every
/// [accentEvery] is higher. Without a [sound] the clicks are short and clean,
/// for the count-in that [findClickDelay] listens for.
Uint8List renderClicks({
  required double bpm,
  required int beats,
  required int accentEvery,
  ClickSound? sound,
}) {
  final perBeat = clickSampleRate * 60 / bpm;
  final length = (perBeat * beats).round();
  final samples = Float64List(length);
  final clickLength = (clickSampleRate * (sound?._seconds ?? 0.04)).round();
  for (var b = 0; b < beats; b++) {
    final start = (b * perBeat).round();
    final accent = b % accentEvery == 0;
    final hz = accent ? 1760.0 : 1175.0;
    for (var i = 0; i < clickLength && start + i < length; i++) {
      final t = i / clickSampleRate;
      final v =
          sound?._at(t, accent) ??
          math.sin(2 * math.pi * hz * t) *
              math.exp(-t * 110) *
              (accent ? 0.85 : 0.6);
      samples[start + i] = v;
    }
  }
  return encodeWav(samples);
}

class Envelope {
  Envelope({this.sampleRate = 44100}) : _block = sampleRate ~/ 200;

  final int sampleRate;
  final int _block;
  final peaks = <double>[];
  int _count = 0;
  double _peak = 0;
  int? _odd;

  double get step => _block / sampleRate;

  void addBytes(Uint8List bytes) {
    var i = 0;
    if (_odd != null && bytes.isNotEmpty) {
      _add(_odd!, bytes[0]);
      _odd = null;
      i = 1;
    }
    for (; i + 1 < bytes.length; i += 2) {
      _add(bytes[i], bytes[i + 1]);
    }
    if (i < bytes.length) _odd = bytes[i];
  }

  void _add(int lo, int hi) {
    final v = (hi << 8) | lo;
    _peak = math.max(_peak, (v >= 32768 ? v - 65536 : v).abs() / 32768);
    if (++_count == _block) {
      peaks.add(_peak);
      _count = 0;
      _peak = 0;
    }
  }
}

/// Finds how late the count-in clicks reached the microphone, in seconds.
/// Covers both speaker and microphone delay. Returns null when the clicks were
/// not clearly heard, for example with headphones.
double? findClickDelay(Envelope envelope, List<double> expected) {
  final delays = <double>[];
  for (final time in expected) {
    final from = math.max(0, (time / envelope.step).floor());
    final to = math.min(
      envelope.peaks.length,
      ((time + 0.4) / envelope.step).ceil(),
    );
    if (to - from < 20) continue;
    final part = envelope.peaks.sublist(from, to);
    final top = part.reduce(math.max);
    if (top < 0.004 || top < 4 * median(part)) continue;
    final at = part.indexWhere((p) => p >= top / 2);
    delays.add((from + at) * envelope.step - time);
  }
  if (delays.length < 3) return null;
  final mid = median(delays);
  final agree = delays.where((d) => (d - mid).abs() < 0.02).length;
  return agree >= 3 ? mid : null;
}
