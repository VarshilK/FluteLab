import 'scales.dart';

enum FluteKey {
  thumb('thumb'),
  thumbFlat('B♭ thumb key'),
  l1('1'),
  l2('2'),
  l3('3'),
  gSharp('G♯ key'),
  r1('1'),
  r2('2'),
  r3('3'),
  trillD('D trill key'),
  trillDSharp('D♯ trill key'),
  eFlat('E♭ key'),
  cSharp('C♯ key'),
  lowC('C key');

  const FluteKey(this.label);
  final String label;
  bool get left => index <= gSharp.index;
}

class Fingering {
  const Fingering(this.keys, [this.note]);

  final Set<FluteKey> keys;

  /// When to use it, or what to watch for.
  final String? note;

  /// For example "Left hand: thumb, 1, 2".
  String describe({required bool left}) {
    final names = [
      for (final k in FluteKey.values)
        if (k.left == left && keys.contains(k)) k.label,
    ];
    return '${left ? 'Left' : 'Right'} hand: '
        '${names.isEmpty ? 'none' : names.join(', ')}';
  }
}

class FluteNote {
  const FluteNote(this.sharp, this.flat, this.fingering, this.alternate);

  /// The note as a natural or a sharp.
  final WrittenNote sharp;

  /// The same note as a flat, when it has one.
  final WrittenNote? flat;
  final Fingering fingering;
  final Fingering? alternate;

  /// Every name of the note, starting with the preferred one.
  List<WrittenNote> names({required bool flats}) =>
      flats ? [?flat, sharp] : [sharp, ?flat];

  /// The name to show, using the flat when asked and when there is one.
  WrittenNote written({required bool flats}) => (flats ? flat : null) ?? sharp;
}

// Checked against the Woodwind Fingering Guide and Yamaha's fingering chart.
// Left hand: T thumb, B the B flat thumb key, G the G sharp key.
// Right hand, after "|": d and s the D and D sharp trill keys, E the E flat
// key, S the C sharp key, C the C key.
const _chart = [
  'T123|123C', 'T123|123S', 'T123|123', 'T123|123E', // C4
  'T123|12E', 'T123|1E', 'T123|3E', 'T123|E', // E4
  'T123G|E', 'T12|E', 'T1|1E', 'T1|E', // G sharp 4
  '1|E', '|E', 'T23|123', 'T23|123E', // C5
  'T123|12E', 'T123|1E', 'T123|3E', 'T123|E', // E5
  'T123G|E', 'T12|E', 'T1|1E', 'T1|E', // G sharp 5
  '1|E', '|E', 'T23|E', 'T123G|123E', // C6
  'T12|12E', 'T13|1E', 'T13|3E', '123|E', // E6
  '23G|E', 'T2|1E', 'T|1d', 'T13|s', // G sharp 6
  '123G|1', // C7
];

const _fast = 'For fast passages. Use the main fingering elsewhere.';
const _thumbFlat = 'Good in flat keys. Move the thumb back for B natural.';
const _alternates = {
  66: ('T123|2E', _fast),
  70: ('B1|E', _thumbFlat),
  78: ('T123|2E', _fast),
  82: ('B1|E', _thumbFlat),
};

const _thumbB = 'Keep the thumb on the B key, not the B♭ key.';
const _notes = {90: _thumbB, 95: _thumbB};

Set<FluteKey> _parse(String code) {
  const l = {
    'T': FluteKey.thumb,
    'B': FluteKey.thumbFlat,
    '1': FluteKey.l1,
    '2': FluteKey.l2,
    '3': FluteKey.l3,
    'G': FluteKey.gSharp,
  };
  const r = {
    '1': FluteKey.r1,
    '2': FluteKey.r2,
    '3': FluteKey.r3,
    'd': FluteKey.trillD,
    's': FluteKey.trillDSharp,
    'E': FluteKey.eFlat,
    'S': FluteKey.cSharp,
    'C': FluteKey.lowC,
  };
  final split = code.indexOf('|');
  return {
    for (var i = 0; i < code.length; i++)
      if (i != split) (i < split ? l : r)[code[i]]!,
  };
}

/// C4 to C7, in order.
final List<FluteNote> fluteNotes = [
  for (var i = 0; i < _chart.length; i++) _build(60 + i, _chart[i]),
];

FluteNote _build(int midi, String code) {
  const letters = [0, 0, 1, 1, 2, 3, 3, 4, 4, 5, 5, 6];
  const raised = [1, 3, 6, 8, 10];
  final step = midi % 12, octave = midi ~/ 12 - 1;
  final isRaised = raised.contains(step);
  final other = _alternates[midi];
  return FluteNote(
    WrittenNote(letters[step], isRaised ? 1 : 0, octave),
    isRaised ? WrittenNote(letters[step] + 1, -1, octave) : null,
    Fingering(_parse(code), _notes[midi]),
    other == null ? null : Fingering(_parse(other.$1), other.$2),
  );
}
