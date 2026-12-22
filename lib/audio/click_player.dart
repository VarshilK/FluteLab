import 'dart:math' as math;

import 'clicks.dart';
import 'wav_player.dart';

abstract class ClickPlayer {
  Future<void> play({
    required double bpm,
    required int beats,
    required int accentEvery,
    required bool loop,
    ClickSound? sound,
    double volume = 1,
  });

  void setVolume(double volume);
  Duration? get position;
  Future<void> stop();
}

ClickPlayer Function() createClickPlayer = SoloudClickPlayer.new;

class SoloudClickPlayer implements ClickPlayer {
  // The engine plays a centred sound at 0.71 of its level. This restores it.
  static const _centre = math.sqrt2;

  final _player = WavPlayer();

  @override
  Future<void> play({
    required double bpm,
    required int beats,
    required int accentEvery,
    required bool loop,
    ClickSound? sound,
    double volume = 1,
  }) => _player.play(
    () => renderClicks(
      bpm: bpm,
      beats: beats,
      accentEvery: accentEvery,
      sound: sound,
    ),
    loop: loop,
    volume: sound == null ? volume : volume * _centre,
  );

  @override
  void setVolume(double volume) => _player.setVolume(volume * _centre);

  @override
  Duration? get position => _player.position;

  @override
  Future<void> stop() => _player.stop();
}
