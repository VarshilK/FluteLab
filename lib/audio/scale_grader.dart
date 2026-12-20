import 'dart:math' as math;

import '../data/scales.dart';
import 'pitch.dart';

enum NoteStatus { correct, early, late, wrongOctave, wrongNote, missed }

class NoteGrade {
  const NoteGrade(this.status, {this.cents, this.offset, this.playedMidi});

  final NoteStatus status;

  /// How sharp (+) or flat (-) the note was.
  final double? cents;

  /// Seconds after (+) or before (-) the beat.
  final double? offset;
  final int? playedMidi;

  bool get rightNote =>
      status == NoteStatus.correct ||
      status == NoteStatus.early ||
      status == NoteStatus.late;
}

class PlayedNote {
  PlayedNote(this.midi, this.start);

  final int midi;
  final double start;
  double end = 0;
  final pitches = <double>[];

  /// Cents from [midi], using the steady middle of the note.
  double get cents {
    final cut = pitches.length ~/ 5;
    final middle = pitches.sublist(cut, pitches.length - cut);
    return (median(middle) - midi) * 100;
  }
}

/// Splits pitch readings into notes. Slurred notes have no gap, so a change of
/// pitch also starts a new note.
List<PlayedNote> findNotes(
  List<PitchReading> readings, {
  required double beat,
  double a4 = 440,
}) {
  final notes = <PlayedNote>[];
  PlayedNote? current;
  for (final r in readings) {
    if (r.hz == null) continue;
    final midi = hzToMidi(r.hz!, a4: a4);
    final same =
        current != null &&
        (midi - current.midi).abs() < 0.7 &&
        r.time - current.end < 0.06;
    if (!same) {
      current = PlayedNote(midi.round(), r.time);
      notes.add(current);
    }
    current
      ..pitches.add(midi)
      ..end = r.time;
  }
  // Drop the brief sounds between notes, then rejoin notes they had split.
  final minimum = math.max(0.06, 0.12 * beat);
  final kept = <PlayedNote>[];
  for (final n in notes) {
    if (n.end - n.start < minimum) continue;
    final last = kept.isEmpty ? null : kept.last;
    if (last != null && last.midi == n.midi && n.start - last.end < 0.1) {
      last
        ..pitches.addAll(n.pitches)
        ..end = n.end;
    } else {
      kept.add(n);
    }
  }
  return kept;
}

/// Grades a performance. [start] is when the first note was due. Notes are
/// aligned in sequence, so one skipped note does not spoil the rest.
List<NoteGrade> gradeScale({
  required List<PitchReading> readings,
  required List<WrittenNote> scale,
  required double start,
  required double beat,
  double a4 = 440,
}) {
  final played = findNotes(
    [
      for (final r in readings)
        if (r.time > start - beat * 0.75) r,
    ],
    beat: beat,
    a4: a4,
  );
  final n = scale.length, m = played.length;
  double offset(int i, int j) => played[j].start - (start + i * beat);
  double cost(int i, int j) {
    final d = (played[j].midi - scale[i].midi).abs();
    final pitch = switch (d) {
      0 => 0.0,
      12 || 24 => 0.7,
      1 || 2 => 0.9,
      _ => 1.2,
    };
    return pitch + 0.6 * math.min(1, offset(i, j).abs() / beat);
  }

  const missed = 1.0, extra = 0.6;
  final table = List.generate(n + 1, (_) => List.filled(m + 1, 0.0));
  for (var i = 1; i <= n; i++) {
    table[i][0] = i * missed;
  }
  for (var j = 1; j <= m; j++) {
    table[0][j] = j * extra;
  }
  for (var i = 1; i <= n; i++) {
    for (var j = 1; j <= m; j++) {
      table[i][j] = [
        table[i - 1][j - 1] + cost(i - 1, j - 1),
        table[i - 1][j] + missed,
        table[i][j - 1] + extra,
      ].reduce(math.min);
    }
  }

  final grades = List.filled(n, const NoteGrade(NoteStatus.missed));
  var i = n, j = m;
  while (i > 0 && j > 0) {
    if (table[i][j] == table[i - 1][j - 1] + cost(i - 1, j - 1)) {
      final note = played[j - 1];
      final late = offset(i - 1, j - 1);
      final difference = (note.midi - scale[i - 1].midi).abs();
      final limit = math.max(0.08, 0.1 * beat);
      grades[i - 1] = NoteGrade(
        difference == 12 || difference == 24
            ? NoteStatus.wrongOctave
            : difference != 0
            ? NoteStatus.wrongNote
            : late > limit
            ? NoteStatus.late
            : late < -limit
            ? NoteStatus.early
            : NoteStatus.correct,
        cents: difference == 0 ? note.cents : null,
        offset: late,
        playedMidi: note.midi,
      );
      i--;
      j--;
    } else if (table[i][j] == table[i - 1][j] + missed) {
      i--;
    } else {
      j--;
    }
  }
  return grades;
}

/// Grades a take whose first note was due at [start], before sound delay.
/// Without a measured [delay], timing is judged against the player's own
/// average. [timed] is false when there is too little playing even for that.
({List<NoteGrade> grades, bool timed}) gradeTake({
  required List<PitchReading> readings,
  required List<WrittenNote> scale,
  required double start,
  required double beat,
  required double? delay,
  double a4 = 440,
}) {
  List<NoteGrade> grade(double extra) => gradeScale(
    readings: readings,
    scale: scale,
    start: start + extra,
    beat: beat,
    a4: a4,
  );
  final grades = grade(delay ?? 0.1);
  if (delay != null) return (grades: grades, timed: true);
  final offsets = [
    for (final g in grades)
      if (g.rightNote) ?g.offset,
  ];
  return offsets.length < 3
      ? (grades: grades, timed: false)
      : (grades: grade(0.1 + median(offsets)), timed: true);
}

/// Marks for the notes played by [now], for showing during a take. A right
/// note appears at once. Anything else waits until the note is surely over, so
/// a mark never flashes up only because the sound has not arrived yet.
Map<int, NoteGrade> gradeSoFar({
  required List<PitchReading> readings,
  required List<WrittenNote> scale,
  required double start,
  required double beat,
  required double now,
  required double? delay,
  double a4 = 440,
}) {
  final begun = ((now - start) / beat).floor() + 1;
  if (begun < 1) return const {};
  final (:grades, :timed) = gradeTake(
    readings: readings,
    scale: scale.sublist(0, math.min(begun, scale.length)),
    start: start,
    beat: beat,
    delay: delay,
    a4: a4,
  );
  const settle = 0.15;
  final over = (now - start - (delay ?? 0.1) - settle) / beat;
  return {
    for (final (i, g) in grades.indexed)
      if (g.rightNote || i + 1 <= over)
        i: g.rightNote && !timed
            ? NoteGrade(
                NoteStatus.correct,
                cents: g.cents,
                playedMidi: g.playedMidi,
              )
            : g,
  };
}

/// One plain sentence about the most useful thing to fix.
String practiceTip(List<NoteGrade> grades, List<WrittenNote> scale) {
  String names(bool Function(NoteGrade) test) => {
    for (var i = 0; i < grades.length; i++)
      if (test(grades[i])) scale[i].name,
  }.take(3).join(', ');
  int count(bool Function(NoteGrade) test) => grades.where(test).length;

  bool wrong(NoteGrade g) => g.status == NoteStatus.wrongNote;
  bool octave(NoteGrade g) => g.status == NoteStatus.wrongOctave;
  bool missed(NoteGrade g) => g.status == NoteStatus.missed;
  if (count(missed) == grades.length) {
    return 'No notes were heard. Move closer to the microphone and try again.';
  }
  if (count(octave) > 0) {
    return 'Some notes sounded in the wrong octave: ${names(octave)}. '
        'Keep the fingering and adjust your air speed and lip opening.';
  }
  if (count(wrong) > 0) {
    return 'Check the fingering for ${names(wrong)}, then play those notes '
        'slowly with the ones on either side.';
  }
  if (count(missed) > 0) {
    return 'Some notes did not sound clearly: ${names(missed)}. '
        'Try a slower tempo.';
  }
  bool late(NoteGrade g) => g.status == NoteStatus.late;
  bool early(NoteGrade g) => g.status == NoteStatus.early;
  if (count(late) + count(early) >= math.max(2, grades.length ~/ 6)) {
    return count(late) >= count(early)
        ? 'You are falling behind the beat. Slow the tempo and tap your foot.'
        : 'You are rushing. Listen for each beat before you move.';
  }
  bool sharp(NoteGrade g) => (g.cents ?? 0) > 15;
  bool flat(NoteGrade g) => (g.cents ?? 0) < -15;
  if (count(sharp) + count(flat) > 0) {
    return count(sharp) >= count(flat)
        ? 'These notes were sharp: ${names(sharp)}. Hold each one against the '
              'tuner and aim the air slightly lower.'
        : 'These notes were flat: ${names(flat)}. Hold each one against the '
              'tuner and aim the air slightly higher.';
  }
  return 'Clean run. Try it a little faster.';
}
