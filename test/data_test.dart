import 'package:flutelab/data/fingerings.dart';
import 'package:flutelab/data/scales.dart';
import 'package:flutelab/vision/angles.dart';
import 'package:flutter_test/flutter_test.dart';

String spell((int, int) tonic, ScaleType type) => buildScale(
  tonic,
  type,
  octaves: 1,
  descend: false,
).map((n) => n.pitchName).join(' ');

PoseFrame pose(
  double time, {
  double shoulderDrop = 0,
  double headDrop = 0,
  double footDrop = 10,
  bool fluteSeen = true,
}) {
  final x = List.filled(35, 320.0), y = List.filled(35, 240.0);
  final seen = List.filled(35, 0.9);
  void put(int i, double px, double py) {
    x[i] = px;
    y[i] = py;
  }

  put(8, 280, 150 + headDrop);
  put(7, 360, 150);
  put(9, 330, 190);
  put(10, 310, 190);
  put(12, 240, 280 + shoulderDrop);
  put(11, 400, 280);
  put(33, 340, 200);
  put(34, 140, 200 + footDrop);
  if (!fluteSeen) seen[33] = seen[34] = 0;
  return PoseFrame(time, x, y, seen);
}

AngleJudge judge(PoseFrame Function(double) frame) {
  final j = AngleJudge();
  for (var t = 0.0; t < 3; t += 0.1) {
    j.add(measureAngles(frame(t)));
  }
  return j;
}

void main() {
  group('scales', () {
    test('are spelled correctly', () {
      expect(spell((0, 0), ScaleType.major), 'C D E F G A B C');
      expect(spell((6, -1), ScaleType.major), 'B♭ C D E♭ F G A B♭');
      expect(spell((3, 1), ScaleType.major), 'F♯ G♯ A♯ B C♯ D♯ E♯ F♯');
      expect(spell((5, 0), ScaleType.minor), 'A B C D E F G A');
      expect(spell((2, -1), ScaleType.minor), 'E♭ F G♭ A♭ B♭ C♭ D♭ E♭');
    });

    test('have the right key signature', () {
      int sig((int, int) tonic, ScaleType type) =>
          keySignature(buildScale(tonic, type, octaves: 1, descend: false));
      expect(sig((0, 0), ScaleType.major), 0);
      expect(sig((4, 0), ScaleType.major), 1);
      expect(sig((3, 0), ScaleType.major), -1);
      expect(sig((3, 1), ScaleType.major), 6);
      expect(sig((2, 0), ScaleType.minor), 1);
      expect(sig((2, -1), ScaleType.minor), -6);
      expect(keyAccidental(2, 0), 1);
      expect(keyAccidental(2, 4), 0);
      expect(keyAccidental(-2, 2), -1);
    });

    test('every key rises by the right steps inside the flute range', () {
      for (final type in ScaleType.values) {
        for (final flats in [false, true]) {
          final tonics = tonicsFor(type, flats: flats);
          expect(
            tonics.map((t) => WrittenNote(t.$1, t.$2, 4).midi % 12).toSet(),
            hasLength(12),
          );
          for (final tonic in tonics) {
            final s = buildScale(tonic, type, octaves: 2, descend: true);
            expect(s, hasLength(29));
            for (var i = 0; i < 15; i++) {
              expect(s[i].midi - s[0].midi, 12 * (i ~/ 7) + type.steps[i % 7]);
              expect(s[i].midi, s[28 - i].midi);
              expect(s[i].accidental.abs(), lessThanOrEqualTo(1));
              expect(s[i].midi, inInclusiveRange(60, 96));
            }
          }
        }
      }
    });

    test('only C major starts an octave higher', () {
      String first((int, int) tonic, ScaleType type) =>
          buildScale(tonic, type, octaves: 1, descend: true).first.name;
      expect(first((0, 0), ScaleType.major), 'C5');
      expect(first((0, 0), ScaleType.minor), 'C4');
      expect(first((1, 0), ScaleType.major), 'D4');
    });

    test('staff positions', () {
      expect(const WrittenNote(2, 0, 4).staffStep, 0); // E4, bottom line
      expect(const WrittenNote(3, 0, 5).staffStep, 8); // F5, top line
      expect(const WrittenNote(0, 0, 4).staffStep, -2); // C4, one ledger line
    });
  });

  group('fingerings', () {
    const t = FluteKey.thumb, e = FluteKey.eFlat;
    const l1 = FluteKey.l1, l2 = FluteKey.l2, l3 = FluteKey.l3;
    const r1 = FluteKey.r1, r2 = FluteKey.r2, r3 = FluteKey.r3;
    Set<FluteKey> keys(int midi) => fluteNotes[midi - 60].fingering.keys;

    test('cover C4 to C7 in order', () {
      expect(fluteNotes, hasLength(37));
      for (var i = 0; i < 37; i++) {
        expect(fluteNotes[i].sharp.midi, 60 + i);
        expect(fluteNotes[i].flat?.midi ?? 60 + i, 60 + i);
      }
      expect(fluteNotes[10].written(flats: false).name, 'A♯4');
      expect(fluteNotes[10].written(flats: true).name, 'B♭4');
      expect(fluteNotes[9].written(flats: true).name, 'A4');
    });

    test('match the published charts at the notes most often confused', () {
      expect(keys(62), {t, l1, l2, l3, r1, r2, r3}); // D4: no E flat key
      expect(keys(66), {t, l1, l2, l3, r3, e}); // F sharp uses finger 3
      expect(keys(72), {l1, e}); // C5: no thumb
      expect(keys(73), {e}); // C sharp 5: open
      expect(keys(74), {t, l2, l3, r1, r2, r3}); // D5: finger 1 up
      expect(keys(86), {t, l2, l3, e}); // D6: right hand up
      expect(keys(91), {l1, l2, l3, e}); // G6: no thumb
      expect(keys(96), {l1, l2, l3, FluteKey.gSharp, r1}); // C7
    });

    test('E5 to B5 repeat the octave below', () {
      for (var m = 64; m <= 71; m++) {
        expect(keys(m + 12), keys(m));
      }
    });
  });

  group('angles', () {
    test('a level player gets no correction', () {
      final j = judge(pose);
      expect(j.head, closeTo(0, 0.1));
      expect(j.shoulders, closeTo(0, 0.1));
      expect(j.flute, closeTo(2.9, 0.1));
      expect(j.hint, startsWith('Looks balanced'));
    });

    test('uneven shoulders name the correct side', () {
      final j = judge((t) => pose(t, shoulderDrop: 25));
      expect(j.shoulders, closeTo(8.9, 0.2));
      expect(j.hint, startsWith('Your right shoulder'));
    });

    test('a low foot end is fine when the head follows it', () {
      final low = judge((t) => pose(t, footDrop: 80));
      expect(low.hint, startsWith('The foot end looks low'));
      final followed = judge((t) => pose(t, footDrop: 80, headDrop: 25));
      expect(followed.hint, startsWith('Looks balanced'));
    });

    test('no verdict without a visible flute or enough frames', () {
      final hidden = judge((t) => pose(t, fluteSeen: false));
      expect(hidden.flute, isNull);
      expect(hidden.hint, startsWith('Hold your flute'));
      final j = AngleJudge()..add(measureAngles(pose(0)));
      expect(j.head, isNull);
      expect(j.hint, startsWith('Hold'));
      final empty = judge((t) => PoseFrame(t, const [], const [], const []));
      expect(empty.hint, startsWith('Move so'));
    });

    test('one bad frame changes nothing', () {
      final j = judge((t) => pose(t, shoulderDrop: t == 0 ? 90 : 0));
      expect(j.hint, startsWith('Looks balanced'));
    });
  });
}
