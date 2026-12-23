import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutelab/audio/clicks.dart';
import 'package:flutelab/audio/flute_tone.dart';
import 'package:flutelab/audio/pitch.dart';
import 'package:flutelab/audio/scale_grader.dart';
import 'package:flutelab/audio/vibrato.dart';
import 'package:flutelab/data/scales.dart';
import 'package:flutter_test/flutter_test.dart';

import 'synth.dart';

void main() {
  group('pitch', () {
    test('every flute note is right within 1 cent, even when detuned', () {
      for (var midi = 60; midi <= 96; midi++) {
        for (final detune in [-20, 0, 13]) {
          final hz = midiToHz(midi + detune / 100);
          final errors = [
            for (final r in (Synth()..tone(hz, 0.5)).read())
              if (r.time > 0.1 && r.time < 0.4)
                (hzToMidi(r.hz!) - hzToMidi(hz)) * 100,
          ];
          expect(errors, hasLength(greaterThan(20)));
          expect(median(errors).abs(), lessThan(1), reason: midiName(midi));
          expect(
            errors.every((e) => e.abs() < 3),
            isTrue,
            reason: midiName(midi),
          );
        }
      }
    });

    test('silence and noise give no note', () {
      final quiet = (Synth()..silence(1)).read();
      expect(quiet.every((r) => r.hz == null), isTrue);
      final random = math.Random(2);
      final noise = Synth()
        ..samples.addAll([
          for (var i = 0; i < rate; i++) (random.nextDouble() - 0.5) * 0.5,
        ]);
      final heard = noise.read().where((r) => r.hz != null).length;
      expect(heard, lessThan(3));
    });

    test('note names', () {
      expect(midiName(69), 'A4');
      expect(midiName(60), 'C4');
      expect(midiName(70), 'A♯4');
      expect(midiName(70, flats: true), 'B♭4');
      expect(hzToMidi(442, a4: 442), closeTo(69, 1e-9));
    });
  });

  test('every played flute note is in tune and starts and ends silent', () {
    for (final a4 in [440.0, 442.0]) {
      for (var midi = 60; midi <= 96; midi++) {
        final pcm = Uint8List.sublistView(renderFluteTone(midi, a4: a4), 44);
        final heard = [
          for (final r in PitchTracker(sampleRate: rate).addBytes(pcm))
            if (r.time > 0.15 && r.time < 1.9) ?r.hz,
        ];
        expect(heard, hasLength(greaterThan(100)), reason: midiName(midi));
        final cents = (hzToMidi(median(heard), a4: a4) - midi) * 100;
        expect(cents.abs(), lessThan(2), reason: midiName(midi));
        final data = ByteData.sublistView(pcm);
        expect(data.getInt16(0, Endian.little), 0);
        expect(data.getInt16(pcm.length - 2, Endian.little), 0);
      }
    }
  });

  group('vibrato', () {
    for (final (hz, rateHz, cents) in [
      (440.0, 5.0, 20.0),
      (880.0, 6.0, 30.0),
      (1568.0, 4.0, 12.0),
      (587.0, 7.0, 25.0),
    ]) {
      test('finds $rateHz per second, $cents cents at $hz Hz', () {
        final readings =
            (Synth()..tone(hz, 2.5, vibratoHz: rateHz, cents: cents)).read();
        final r = analyseVibrato(readings.where((r) => r.time < 2.4).toList());
        expect(r.state, VibratoState.vibrato);
        expect(r.rate, closeTo(rateHz, 0.2));
        expect(r.cents, closeTo(cents, cents * 0.15));
        expect(r.evenness, greaterThan(0.85));
      });
    }

    test('finds vibrato that is only in the loudness', () {
      final readings = (Synth()..tone(660, 2.5, vibratoHz: 5, loudnessDb: 3))
          .read();
      final r = analyseVibrato(readings.where((r) => r.time < 2.4).toList());
      expect(r.state, VibratoState.vibrato);
      expect(r.rate, closeTo(5, 0.2));
      expect(r.cents, 0);
      expect(r.loudnessDb, closeTo(3, 0.5));
    });

    test('a straight note has none and silence is not judged', () {
      final steady = (Synth()..tone(660, 2.5)).read();
      expect(
        analyseVibrato(steady.where((r) => r.time < 2.4).toList()).state,
        VibratoState.steady,
      );
      expect(
        analyseVibrato((Synth()..silence(2.5)).read()).state,
        VibratoState.listening,
      );
    });

    test('a new note and a short dropout do not hide vibrato', () {
      final s = Synth()
        ..tone(523.25, 0.8)
        ..tone(659.25, 1.0, vibratoHz: 5, cents: 20)
        ..silence(0.04)
        ..tone(659.25, 1.0, vibratoHz: 5, cents: 20);
      final r = analyseVibrato(s.read());
      expect(r.state, VibratoState.vibrato);
      expect(r.rate, closeTo(5, 0.3));
    });

    test('changing notes is not vibrato', () {
      final s = Synth();
      for (var i = 0; i < 10; i++) {
        s.tone(i.isEven ? 523.25 : 587.33, 0.25);
      }
      expect(analyseVibrato(s.read()).state, VibratoState.listening);
    });
  });

  group('clicks', () {
    test('beats fall on exact samples', () {
      for (final bpm in [30.0, 77.0, 120.0, 300.0]) {
        final wav = renderClicks(bpm: bpm, beats: 4, accentEvery: 4);
        final data = ByteData.sublistView(wav);
        final samples = (wav.length - 44) ~/ 2;
        expect(samples, closeTo(4 * 60 / bpm * clickSampleRate, 0.5));
        for (var b = 0; b < 4; b++) {
          final at = (b * 60 / bpm * clickSampleRate).round();
          expect(data.getInt16(44 + (at + 5) * 2, Endian.little), isNot(0));
          if (b > 0) {
            expect(data.getInt16(44 + (at - 5) * 2, Endian.little), 0);
          }
        }
      }
    });

    test('every metronome sound is louder than before and never clips', () {
      // Total energy of one second at 60 BPM, and the highest peak.
      (double, int) measure(ClickSound? sound) {
        final data = ByteData.sublistView(
          renderClicks(bpm: 60, beats: 1, accentEvery: 4, sound: sound),
          44,
        );
        var energy = 0.0, peak = 0;
        for (var i = 0; i < data.lengthInBytes; i += 2) {
          final v = data.getInt16(i, Endian.little);
          energy += v * v / 32768 / 32768;
          peak = math.max(peak, v.abs());
        }
        return (energy, peak);
      }

      final (old, _) = measure(null);
      for (final sound in ClickSound.values) {
        final (energy, peak) = measure(sound);
        final gain = 10 * math.log(energy / old) / math.ln10;
        printOnFailure('$sound $gain dB');
        expect(gain, greaterThan(9), reason: '$sound');
        expect(peak, lessThanOrEqualTo(32767));
      }
    });

    test('speaker and microphone delay is measured', () {
      final clicks = renderClicks(bpm: 90, beats: 4, accentEvery: 4);
      final s = Synth()..silence(0.5 + 0.137);
      final data = ByteData.sublistView(clicks, 44);
      for (var i = 0; i < data.lengthInBytes; i += 2) {
        s.samples.add(data.getInt16(i, Endian.little) / 32768 * 0.1);
      }
      final expected = [for (var i = 0; i < 4; i++) 0.5 + i * 60 / 90];
      expect(
        findClickDelay(Envelope()..addBytes(s.bytes), expected),
        closeTo(0.137, 0.008),
      );
      final silent = Synth()..silence(4);
      expect(
        findClickDelay(Envelope()..addBytes(silent.bytes), expected),
        isNull,
      );
    });
  });

  group('scale grading', () {
    final scale = buildScale(
      (4, 0),
      ScaleType.major,
      octaves: 1,
      descend: true,
    );
    const beat = 0.6, start = 1.0;

    List<NoteGrade> play(
      List<double?> midi, {
      Map<int, double> shift = const {},
    }) {
      final s = Synth();
      for (var i = 0; i < midi.length; i++) {
        final at = start + i * beat + (shift[i] ?? 0);
        if (s.seconds < at) s.silence(at - s.seconds);
        final next = start + (i + 1) * beat + (shift[i + 1] ?? 0);
        if (midi[i] case final m?) s.tone(midiToHz(m), next - s.seconds);
      }
      s.silence(0.3);
      return gradeScale(
        readings: s.read(),
        scale: scale,
        start: start,
        beat: beat,
      );
    }

    List<double?> right() => [for (final n in scale) n.midi.toDouble()];
    List<int> bad(List<NoteGrade> g) => [
      for (var i = 0; i < g.length; i++)
        if (g[i].status != NoteStatus.correct) i,
    ];

    test('a clean scale is all correct and in tune', () {
      final g = play(right());
      expect(bad(g), isEmpty);
      expect(g.every((n) => n.cents!.abs() < 3), isTrue);
      expect(g.every((n) => n.offset!.abs() < 0.04), isTrue);
      expect(practiceTip(g, scale), startsWith('Clean run'));
    });

    test('a wrong note marks only that note', () {
      final g = play(right()..[3] = right()[3]! + 1);
      expect(bad(g), [3]);
      expect(g[3].status, NoteStatus.wrongNote);
      expect(g[3].playedMidi, scale[3].midi + 1);
    });

    test('a missed note does not spoil the rest', () {
      final g = play(right()..[5] = null);
      expect(bad(g), [5]);
      expect(g[5].status, NoteStatus.missed);
    });

    test('wrong octave is named', () {
      final g = play(right()..[2] = right()[2]! + 12);
      expect(bad(g), [2]);
      expect(g[2].status, NoteStatus.wrongOctave);
    });

    test('late and early notes are measured', () {
      final g = play(right(), shift: {4: 0.15, 9: -0.15});
      expect(bad(g), [4, 9]);
      expect(g[4].status, NoteStatus.late);
      expect(g[4].offset, closeTo(0.15, 0.04));
      expect(g[9].status, NoteStatus.early);
    });

    test('a sharp note is right but out of tune', () {
      final g = play(right()..[6] = right()[6]! + 0.25);
      expect(g[6].rightNote, isTrue);
      expect(g[6].cents, closeTo(25, 4));
      expect(practiceTip(g, scale), contains(scale[6].name));
    });

    test('live marks appear as notes are played and never too soon', () {
      final s = Synth()..silence(start + 0.12);
      for (var i = 0; i < scale.length; i++) {
        if (i == 5) {
          s.silence(beat);
        } else {
          s.tone(midiToHz(scale[i].midi + (i == 3 ? 1 : 0)), beat);
        }
      }
      final all = s.read();
      for (final delay in [0.12, null]) {
        final firstSeen = <int, double>{};
        for (var now = 0.0; now < start + beat * 16; now += 0.1) {
          final marks = gradeSoFar(
            readings: all.where((r) => r.time <= now).toList(),
            scale: scale,
            start: start,
            beat: beat,
            now: now,
            delay: delay,
          );
          for (final MapEntry(key: i, value: g) in marks.entries) {
            firstSeen.putIfAbsent(i, () => now);
            expect(g.status, switch (i) {
              3 => NoteStatus.wrongNote,
              5 => NoteStatus.missed,
              _ => NoteStatus.correct,
            }, reason: 'note $i at $now, delay $delay');
          }
        }
        expect(firstSeen, hasLength(scale.length));
        for (final MapEntry(key: i, value: at) in firstSeen.entries) {
          final due = start + i * beat;
          final wrong = i == 3 || i == 5;
          expect(at, inInclusiveRange(due, due + (wrong ? 1.7 : 0.8) * beat));
        }
      }
    });

    test('silence is never graded as playing', () {
      final g = play(List.filled(scale.length, null));
      expect(g.every((n) => n.status == NoteStatus.missed), isTrue);
      expect(practiceTip(g, scale), startsWith('No notes'));
    });
  });
}
