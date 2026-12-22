import 'flute_tone.dart';
import 'wav_player.dart';

abstract class NotePlayer {
  Future<void> play(int midi, {required double a4});
  Future<void> stop();
}

NotePlayer Function() createNotePlayer = FluteNotePlayer.new;

class FluteNotePlayer implements NotePlayer {
  final _player = WavPlayer();

  @override
  Future<void> play(int midi, {required double a4}) =>
      _player.play(() => renderFluteTone(midi, a4: a4));

  @override
  Future<void> stop() => _player.stop();
}
