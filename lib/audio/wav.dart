import 'dart:typed_data';

const wavSampleRate = 44100;

/// Packs samples between -1 and 1 into a mono 16-bit WAV file.
Uint8List encodeWav(Float64List samples) {
  final length = samples.length;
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
  wav.setUint32(24, wavSampleRate, Endian.little);
  wav.setUint32(28, wavSampleRate * 2, Endian.little);
  wav.setUint16(32, 2, Endian.little);
  wav.setUint16(34, 16, Endian.little);
  tag(36, 'data');
  wav.setUint32(40, length * 2, Endian.little);
  for (var i = 0; i < length; i++) {
    wav.setInt16(44 + i * 2, (samples[i] * 32767).round(), Endian.little);
  }
  return wav.buffer.asUint8List();
}
