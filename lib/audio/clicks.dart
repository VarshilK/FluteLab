import 'dart:math' as math;
import 'dart:typed_data';

import 'pitch.dart' show median;

const clickSampleRate = 44100;

/// Renders [beats] metronome clicks as a WAV file. Because beats are placed by
/// sample, looping the file keeps exact time. The first beat of every
/// [accentEvery] is higher.
Uint8List renderClicks({
  required double bpm,
  required int beats,
  required int accentEvery,
}) {
  final perBeat = clickSampleRate * 60 / bpm;
  final length = (perBeat * beats).round();
  final wav = ByteData(44 + length * 2);
  void tag(int at, String s) {
    for (var i = 0; i < 4; i++) {
      wav.setUint8(at + i, s.codeUnitAt(i));
    }
  }

  tag(0, 'RIFF');
  wav.setUint32(4, 36 + length * 2, Endian.little);
  tag(8, 'WAVE');
  tag(12, 'fmt ');
  wav.setUint32(16, 16, Endian.little);
  wav.setUint16(20, 1, Endian.little);
  wav.setUint16(22, 1, Endian.little);
  wav.setUint32(24, clickSampleRate, Endian.little);
  wav.setUint32(28, clickSampleRate * 2, Endian.little);
  wav.setUint16(32, 2, Endian.little);
  wav.setUint16(34, 16, Endian.little);
  tag(36, 'data');
  wav.setUint32(40, length * 2, Endian.little);

  const clickLength = clickSampleRate * 40 ~/ 1000;
  for (var b = 0; b < beats; b++) {
    final start = (b * perBeat).round();
    final accent = b % accentEvery == 0;
    final hz = accent ? 1760.0 : 1175.0;
    for (var i = 0; i < clickLength && start + i < length; i++) {
      final t = i / clickSampleRate;
      final v =
          math.sin(2 * math.pi * hz * t) *
          math.exp(-t * 110) *
          (accent ? 0.85 : 0.6);
      wav.setInt16(44 + (start + i) * 2, (v * 32767).round(), Endian.little);
    }
  }
  return wav.buffer.asUint8List();
}

/// Peak level of each 5 ms of audio, used to find clicks precisely.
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
