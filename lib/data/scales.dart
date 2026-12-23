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

/// Sharps (positive) or flats (negative) in the key signature of [notes].
int keySignature(List<WrittenNote> notes) {
  final sharps = {
    for (final n in notes)
      if (n.accidental > 0) n.letter,
  };
  final flats = {
    for (final n in notes)
      if (n.accidental < 0) n.letter,
  };
  return sharps.isNotEmpty ? sharps.length : -flats.length;
}

/// The accidental the key signature gives [letter].
int keyAccidental(int signature, int letter) {
  const sharpOrder = [3, 0, 4, 1, 5, 2, 6], flatOrder = [6, 2, 5, 1, 4, 0, 3];
  if (signature > 0) return sharpOrder.take(signature).contains(letter) ? 1 : 0;
  return flatOrder.take(-signature).contains(letter) ? -1 : 0;
}

enum ScaleType {
  major('Major', [0, 2, 4, 5, 7, 9, 11]),
  minor('Natural minor', [0, 2, 3, 5, 7, 8, 10]);

  const ScaleType(this.label, this.steps);
  final String label;
  final List<int> steps;
}

/// The twelve keys, as (letter, accidental). [flats] picks between two names
/// when both are standard, such as F sharp and G flat major. The rest keep
/// their usual name: A sharp major, for one, would need double sharps.
List<(int, int)> tonicsFor(ScaleType type, {bool flats = false}) =>
    switch (type) {
      ScaleType.major => [
        (0, 0), flats ? (1, -1) : (0, 1), (1, 0), (2, -1), (2, 0), (3, 0), //
        flats ? (4, -1) : (3, 1), (4, 0), (5, -1), (5, 0), (6, -1), (6, 0),
      ],
      ScaleType.minor => [
        (0, 0), (0, 1), (1, 0), flats ? (2, -1) : (1, 1), (2, 0), (3, 0), //
        (3, 1), (4, 0), flats ? (5, -1) : (4, 1), (5, 0), //
        flats ? (6, -1) : (5, 1), (6, 0),
      ],
    };

List<WrittenNote> buildScale(
  (int, int) tonic,
  ScaleType type, {
  required int octaves,
  required bool descend,
}) {
  // C major starts on C5, the usual flute register. Every other key starts in
  // octave 4, so two octaves always stay within C4 to C7.
  final first = type == ScaleType.major && tonic == (0, 0) ? 5 : 4;
  final root = WrittenNote(tonic.$1, tonic.$2, first);
  final up = <WrittenNote>[];
  for (var i = 0; i <= octaves * 7; i++) {
    final position = tonic.$1 + i;
    final letter = position % 7;
    final octave = first + position ~/ 7;
    final target = root.midi + 12 * (i ~/ 7) + type.steps[i % 7];
    final natural = WrittenNote(letter, 0, octave).midi;
    up.add(WrittenNote(letter, target - natural, octave));
  }
  return [...up, if (descend) ...up.reversed.skip(1)];
}
