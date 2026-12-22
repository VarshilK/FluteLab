import 'clicks.dart';
import 'wav_player.dart';

abstract class ClickPlayer {
  Future<void> play({
    required double bpm,
    required int beats,
    required int accentEvery,
    required bool loop,
  });

  Duration? get position;
  Future<void> stop();
}

ClickPlayer Function() createClickPlayer = SoloudClickPlayer.new;

class SoloudClickPlayer implements ClickPlayer {
  final _player = WavPlayer();

  @override
  Future<void> play({
    required double bpm,
    required int beats,
    required int accentEvery,
    required bool loop,
  }) => _player.play(
    () => renderClicks(bpm: bpm, beats: beats, accentEvery: accentEvery),
    loop: loop,
  );

  @override
  Duration? get position => _player.position;

  @override
  Future<void> stop() => _player.stop();
}
