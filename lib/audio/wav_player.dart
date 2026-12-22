import 'dart:typed_data';

import 'package:flutter_soloud/flutter_soloud.dart';

import 'wav.dart';

/// Plays one generated WAV at a time on the shared sound engine.
class WavPlayer {
  static final _engine = SoLoud.instance;
  static Future<void>? _starting;
  static int _files = 0;

  AudioSource? _source;
  SoundHandle? _handle;
  int _request = 0;
  double _volume = 1;

  static Future<void> _ready() async {
    if (_engine.isInitialized) return;
    try {
      await (_starting ??= _engine.init(
        sampleRate: wavSampleRate,
        bufferSize: 1024,
      ));
    } finally {
      _starting = null;
    }
  }

  Future<void> play(
    Uint8List Function() render, {
    bool loop = false,
    double volume = 1,
  }) async {
    _volume = volume;
    final request = ++_request;
    await _ready();
    if (request != _request) return;
    final source = await _engine.loadMem('sound${_files++}.wav', render());
    if (request == _request) await _clear();
    if (request != _request) {
      await _engine.disposeSource(source);
      return;
    }
    _source = source;
    _handle = _engine.play(source, looping: loop, volume: _volume);
  }

  /// Changes the volume, from 0 to 1, without restarting the sound.
  void setVolume(double volume) {
    _volume = volume;
    final handle = _handle;
    if (handle == null || !_engine.getIsValidVoiceHandle(handle)) return;
    _engine.setVolume(handle, volume);
  }

  Duration? get position {
    final handle = _handle;
    if (handle == null || !_engine.getIsValidVoiceHandle(handle)) return null;
    return _engine.getPosition(handle);
  }

  Future<void> stop() {
    _request++;
    return _clear();
  }

  Future<void> _clear() async {
    final source = _source;
    _source = null;
    _handle = null;
    if (source != null) await _engine.disposeSource(source);
  }
}
