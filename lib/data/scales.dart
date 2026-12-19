/// A written note: letter, accidental and octave, so it is spelled correctly.
class WrittenNote {
  const WrittenNote(this.letter, this.accidental, this.octave);

  /// 0 is C and 6 is B.
  final int letter;

  /// -1 flat, 0 natural, 1 sharp.
  final int accidental;
  final int octave;

  static const _semitones = [0, 2, 4, 5, 7, 9, 11];

  int get midi => 12 * (octave + 1) + _semitones[letter] + accidental;

  /// Staff steps above the bottom line (E4) of the treble staff.
  int get staffStep => (octave - 4) * 7 + letter - 2;

  String get pitchName =>
      '${'CDEFGAB'[letter]}${switch (accidental) {
        1 => '♯',
        -1 => '♭',
        _ => '',
      }}';

  String get name => '$pitchName$octave';
}

enum ScaleType {
  major('Major', [0, 2, 4, 5, 7, 9, 11]),
  minor('Natural minor', [0, 2, 3, 5, 7, 8, 10]);

  const ScaleType(this.label, this.steps);
  final String label;
  final List<int> steps;
}

/// Keys in common use, as (letter, accidental).
List<(int, int)> tonicsFor(ScaleType type) => switch (type) {
  ScaleType.major => const [
    (0, 0), (1, -1), (1, 0), (2, -1), (2, 0), (3, 0), //
    (3, 1), (4, 0), (5, -1), (5, 0), (6, -1), (6, 0),
  ],
  ScaleType.minor => const [
    (0, 0), (0, 1), (1, 0), (2, -1), (2, 0), (3, 0), //
    (3, 1), (4, 0), (4, 1), (5, 0), (6, -1), (6, 0),
  ],
};

List<WrittenNote> buildScale(
  (int, int) tonic,
  ScaleType type, {
  required int octaves,
  required bool descend,
}) {
  final root = WrittenNote(tonic.$1, tonic.$2, 4);
  final up = <WrittenNote>[];
  for (var i = 0; i <= octaves * 7; i++) {
    final position = tonic.$1 + i;
    final letter = position % 7;
    final octave = 4 + position ~/ 7;
    final target = root.midi + 12 * (i ~/ 7) + type.steps[i % 7];
    final natural = WrittenNote(letter, 0, octave).midi;
    up.add(WrittenNote(letter, target - natural, octave));
  }
  return [...up, if (descend) ...up.reversed.skip(1)];
}
