import 'package:flutter_soloud/flutter_soloud.dart';

import 'clicks.dart';

abstract class ClickPlayer {
  Future<void> play({
    required double bpm,
    required int beats,
    required int accentEvery,
    required bool loop,
  });

  /// Time into the current sound, or null when nothing is playing.
  Duration? get position;
  Future<void> stop();
}

/// Replaced in tests.
ClickPlayer Function() createClickPlayer = SoloudClickPlayer.new;

class SoloudClickPlayer implements ClickPlayer {
  static final _engine = SoLoud.instance;
  static int _files = 0;

  AudioSource? _source;
  SoundHandle? _handle;
  int _request = 0;

  @override
  Future<void> play({
    required double bpm,
    required int beats,
    required int accentEvery,
    required bool loop,
  }) async {
    final request = ++_request;
    if (!_engine.isInitialized) {
      await _engine.init(sampleRate: clickSampleRate, bufferSize: 1024);
    }
    final source = await _engine.loadMem(
      'clicks${_files++}.wav',
      renderClicks(bpm: bpm, beats: beats, accentEvery: accentEvery),
    );
    if (request == _request) await _clear();
    if (request != _request) {
      await _engine.disposeSource(source);
      return;
    }
    _source = source;
    _handle = _engine.play(source, looping: loop);
  }

  @override
  Duration? get position {
    final handle = _handle;
    if (handle == null || !_engine.getIsValidVoiceHandle(handle)) return null;
    return _engine.getPosition(handle);
  }

  @override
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
