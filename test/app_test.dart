import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutelab/app/settings.dart';
import 'package:flutelab/app/theme.dart';
import 'package:flutelab/audio/click_player.dart';
import 'package:flutelab/audio/clicks.dart';
import 'package:flutelab/audio/mic.dart';
import 'package:flutelab/audio/note_player.dart';
import 'package:flutelab/coach/coach.dart';
import 'package:flutelab/features/angle_page.dart';
import 'package:flutelab/features/metronome_page.dart';
import 'package:flutelab/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'synth.dart';

class FakeMic implements Mic {
  static FakeMic? last;
  static bool denied = false;
  late void Function(Uint8List) onData;
  late void Function() onInterrupted;
  bool stopped = false;

  @override
  Future<void> start(
    void Function(Uint8List) onData,
    void Function() onInterrupted,
  ) async {
    if (denied) throw MicDenied();
    last = this;
    this.onData = onData;
    this.onInterrupted = onInterrupted;
  }

  @override
  Future<void> stop() async => stopped = true;

  void hear(Synth s) => onData(s.bytes);
}

class FakeClicks implements ClickPlayer {
  static FakeClicks? last;
  double? bpm;
  ClickSound? sound;
  double volume = 1;
  bool playing = false;

  @override
  Future<void> play({
    required double bpm,
    required int beats,
    required int accentEvery,
    required bool loop,
    ClickSound? sound,
    double volume = 1,
  }) async {
    last = this;
    this.sound = sound;
    this.volume = volume;
    this.bpm = bpm;
    playing = true;
  }

  @override
  void setVolume(double volume) => this.volume = volume;

  Duration at = Duration.zero;

  @override
  Duration? get position => playing ? at : null;

  @override
  Future<void> stop() async => playing = false;
}

class FakeNotes implements NotePlayer {
  static final played = <(int, double)>[];
  static bool playing = false;
  static bool broken = false;

  @override
  Future<void> play(int midi, {required double a4}) async {
    if (broken) throw StateError('no sound');
    played.add((midi, a4));
    playing = true;
  }

  @override
  Future<void> stop() async => playing = false;
}

class FakeCoach implements Coach {
  final asked = <List<CoachMessage>>[];
  late StreamController<String> answer;

  @override
  Stream<String> ask(List<CoachMessage> conversation) {
    asked.add(conversation);
    answer = StreamController();
    return answer.stream;
  }
}

Future<void> open(
  WidgetTester tester, {
  String? tool,
  bool training = false,
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const FluteLabApp());
  if (training) {
    await tester.tap(find.text('Advanced Tools'));
    await tester.pumpAndSettle();
  }
  if (tool != null) {
    await tester.tap(find.text(tool));
    await tester.pumpAndSettle();
  }
}

Future<void> press(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text));
  await tester.pump();
  await tester.tap(find.text(text));
  await tester.pump();
}

double contrast(Color a, Color b) {
  final l = [a.computeLuminance(), b.computeLuminance()]..sort();
  return (l[1] + 0.05) / (l[0] + 0.05);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    createMic = FakeMic.new;
    createClickPlayer = FakeClicks.new;
    createNotePlayer = FakeNotes.new;
    FakeNotes.played.clear();
    FakeNotes.playing = FakeNotes.broken = false;
    createCoach = () => null;
    coachRest.value = null;
    lastPractice.value = null;
    FakeMic.denied = false;
    settings.theme.value = ThemeMode.dark;
    settings.a4.value = 440;
    settings.flats.value = false;
    settings.liveMarks.value = true;
    settings.clickSound.value = ClickSound.click;
    settings.beatColors.value = false;
  });

  testWidgets('three pages, and only the coach is unfinished on web', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('Flute Studio'), findsOneWidget);
    settings.instrument.value = Instrument.clarinet;
    await tester.pump();
    expect(find.text('Clarinet Studio'), findsOneWidget);
    settings.instrument.value = Instrument.flute;
    await tester.pump();
    for (final t in [
      'Metronome', 'Tuner', 'Vibrato Scanner', 'Fingering Chart', //
    ]) {
      expect(find.text(t), findsOneWidget);
    }
    expect(find.text('Coming soon'), findsNothing);

    await tester.tap(find.text('Advanced Tools'));
    await tester.pumpAndSettle();
    expect(find.text('Scales Practice'), findsOneWidget);
    expect(find.text('Coming soon'), findsNWidgets(2));
    expect(find.text('Ask Your Coach'), findsOneWidget);

    await tester.tap(find.text('About'));
    await tester.pumpAndSettle();
    expect(find.text('Varshil Kaipu'), findsOneWidget);
    expect(find.text('Ryan Dennis'), findsOneWidget);
    expect(find.text('Cofounder'), findsOneWidget);
    expect(find.textContaining('—'), findsNothing);
    expect(find.textContaining('Glass'), findsNothing);
  });

  testWidgets('settings change the app', (tester) async {
    await open(tester);
    await tester.tap(find.text('About'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Light'));
    await tester.pumpAndSettle();
    final context = tester.element(find.text('Team'));
    expect(Theme.of(context).brightness, Brightness.light);
    await tester.ensureVisible(find.byTooltip('Raise tuning reference'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Raise tuning reference'));
    await tester.pump();
    expect(find.text('A = 441 Hz'), findsOneWidget);
  });

  test('text is readable in both themes', () {
    for (final theme in [lightTheme, darkTheme]) {
      final c = theme.colorScheme;
      for (final back in [c.surface, theme.scaffoldBackgroundColor]) {
        for (final front in [
          c.onSurface, c.onSurfaceVariant, c.primary, //
          c.good, c.caution, c.bad, //
        ]) {
          // rgb(22, 163, 74) is the team's chosen test green: 3.3:1 on white,
          // below the 4.5:1 normally needed for small text.
          final least =
              front == c.primary && c.primary == const Color(0xFF16A34A)
              ? 3.0
              : 4.5;
          expect(contrast(front, back), greaterThan(least), reason: '$front');
        }
        expect(contrast(c.outline, back), greaterThan(3));
      }
      expect(contrast(c.onPrimary, c.primary), greaterThan(4.5));
      for (final beat in c.beats) {
        expect(
          contrast(StatusColors.textOn(beat), beat),
          greaterThan(4.5),
          reason: '$beat',
        );
      }
      expect(
        contrast(c.onPrimaryContainer, c.primaryContainer),
        greaterThan(4.5),
      );
    }
  });

  testWidgets('every page fits phones and wide screens', (tester) async {
    for (final size in const [
      Size(320, 568),
      Size(390, 844),
      Size(844, 390),
      Size(1280, 800),
    ]) {
      for (final (tool, training) in [
        ('Metronome', false), ('Tuner', false), //
        ('Vibrato Scanner', false), ('Fingering Chart', false),
        ('Scales Practice', true), ('Sheet Music', true),
      ]) {
        await open(tester, tool: tool, training: training, size: size);
        expect(tester.takeException(), isNull, reason: '$tool $size');
        await tester.pumpWidget(const SizedBox());
      }
    }
  });

  testWidgets('metronome starts, changes tempo and stops', (tester) async {
    await open(tester, tool: 'Metronome');
    await press(tester, 'Start');
    expect(FakeClicks.last!.playing, isTrue);
    expect(FakeClicks.last!.bpm, 80);
    await tester.tap(find.byTooltip('Faster'));
    await tester.pump(const Duration(milliseconds: 250));
    expect(FakeClicks.last!.bpm, 81);
    await press(tester, 'Stop');
    expect(FakeClicks.last!.playing, isFalse);
  });

  test('tempo names change at the marked speeds', () {
    expect([30, 40, 60, 66, 76, 108, 120, 168, 200, 300].map(tempoName), [
      'Grave', 'Largo', 'Larghetto', 'Adagio', 'Andante', 'Moderato', //
      'Allegro', 'Presto', 'Prestissimo', 'Prestissimo',
    ]);
    expect([39, 119, 167, 199].map(tempoName), [
      'Grave', 'Moderato', 'Allegro', 'Presto', //
    ]);
  });

  testWidgets('metronome sound and color can be changed', (tester) async {
    await open(tester, tool: 'Metronome');
    expect(find.text('Andante'), findsOneWidget);
    await press(tester, 'Start');
    final player = FakeClicks.last!;
    expect(player.sound, ClickSound.click);
    expect(player.volume, 1);
    expect(find.text('Volume'), findsNothing);

    await press(tester, 'Click');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Cowbell').last);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    expect(player.sound, ClickSound.cowbell);

    Color number() =>
        Theme.of(tester.element(find.text('80'))).scaffoldBackgroundColor;
    final plain = number();
    await tester.ensureVisible(find.byType(Switch));
    await tester.pump();
    await tester.tap(find.byType(Switch));
    await tester.pump(const Duration(milliseconds: 20));
    expect(settings.beatColors.value, isTrue);
    expect(
      find.text('Change color on each click (EPILEPSY WARNING)'),
      findsOneWidget,
    );
    final seen = <Color>{plain};
    for (var beat = 0; beat < 4; beat++) {
      player.at = Duration(milliseconds: beat * 750 + 10);
      await tester.pump(const Duration(milliseconds: 20));
      seen.add(number());
    }
    expect(seen, hasLength(5));
    await press(tester, 'Stop');
    expect(number(), plain);
  });

  testWidgets('metronome settings are saved', (tester) async {
    final first = Settings();
    await first.load();
    first.clickSound.value = ClickSound.wood;
    first.beatColors.value = true;
    await tester.pump();
    final second = Settings();
    await second.load();
    expect(second.clickSound.value, ClickSound.wood);
    expect(second.beatColors.value, isTrue);
  });

  testWidgets('tuner names the note and never invents one', (tester) async {
    await open(tester, tool: 'Tuner');
    await press(tester, 'Start');
    final mic = FakeMic.last!;
    mic.hear(Synth()..silence(0.5));
    await tester.pump();
    expect(find.text('No note detected'), findsOneWidget);
    expect(find.text('--'), findsOneWidget);
    mic.hear(Synth()..tone(440, 0.5));
    await tester.pump();
    expect(find.text('A4'), findsOneWidget);
    expect(find.text('In tune'), findsOneWidget);
    mic.hear(Synth()..tone(440 * math.pow(2, 20 / 1200).toDouble(), 0.5));
    await tester.pump();
    expect(find.text('20 cents sharp'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(mic.stopped, isTrue);
  });

  testWidgets('the coach never pretends to be connected', (tester) async {
    await open(tester, training: true);
    await tester.tap(find.text('Give me a 15 minute warm-up'));
    await tester.pumpAndSettle();
    expect(find.text('Give me a 15 minute warm-up'), findsOneWidget);
    expect(find.textContaining('not connected yet'), findsOneWidget);
    expect(find.text('Try again'), findsNothing);
    await tester.tap(find.byTooltip('New chat'));
    await tester.pumpAndSettle();
    expect(find.text('What are you working on?'), findsOneWidget);
  });

  testWidgets('coach answers stream in, stop, fail and retry', (tester) async {
    final coach = FakeCoach();
    createCoach = () => coach;
    lastPractice.value = const PracticeResult('G major, 14 of 15 right', 'x');
    await open(tester, training: true);

    await tester.tap(find.text('G major, 14 of 15 right'));
    await tester.enterText(find.byType(TextField), 'Why is F sharp hard?');
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pump();
    expect(coach.asked.single.last.text, 'Why is F sharp hard?');
    expect(coach.asked.single.last.attachment!.details, 'x');
    expect(find.text('Thinking'), findsOneWidget);
    coach.answer.add('Use your ');
    await tester.pump();
    coach.answer.add('third finger.');
    await tester.pump();
    expect(find.text('Use your third finger.'), findsOneWidget);
    await coach.answer.close();
    await tester.pump();

    await tester.enterText(find.byType(TextField), 'And then?');
    await tester.pump();
    await tester.tap(find.byTooltip('Send'));
    await tester.pump();
    expect(coach.asked.last, hasLength(3));
    expect(coach.asked.last.last.attachment, isNull);
    coach.answer.addError(const CoachException('Server busy.'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Server busy.'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(find.text('Thinking'), findsNothing);

    await tester.tap(find.text('Try again'));
    await tester.pump();
    expect(coach.asked.last, hasLength(3));
    coach.answer.add('Partial');
    await tester.pump();
    await tester.tap(find.byTooltip('Stop'));
    await tester.pump();
    expect(find.text('Partial'), findsOneWidget);
    expect(coach.answer.hasListener, isFalse);
  });

  testWidgets('the daily limit stops new questions', (tester) async {
    final coach = FakeCoach();
    createCoach = () => coach;
    await open(tester, training: true);
    await tester.tap(find.text('Give me a 15 minute warm-up'));
    await tester.pump();
    coach.answer.addError(
      CoachException(
        'The coach is resting until tomorrow.',
        canRetry: false,
        rest: CoachRest(
          DateTime.now().add(const Duration(hours: 1)),
          'The coach is resting until tomorrow.',
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('The coach is resting until tomorrow.'), findsOneWidget);
    expect(find.text('What are you working on?'), findsOneWidget);
    expect(find.text('Thinking'), findsNothing);
    expect(find.text('Try again'), findsNothing);
    expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);
    final suggestion = find.ancestor(
      of: find.text('How do I start learning vibrato?'),
      matching: find.byType(OutlinedButton),
    );
    expect(tester.widget<OutlinedButton>(suggestion).enabled, isFalse);
    await tester.tap(suggestion, warnIfMissed: false);
    await tester.pump();
    expect(coach.asked, hasLength(1));
  });

  testWidgets('the phone keyboard leaves room for the coach', (tester) async {
    await open(tester, training: true);
    await tester.enterText(find.byType(TextField), 'Hello');
    tester.view.viewInsets = const FakeViewPadding(bottom: 330);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Scales Practice'), findsNothing);
    expect(find.text('Hello'), findsOneWidget);
    expect(tester.getRect(find.byType(TextField)).bottom, lessThan(844 - 330));
  });

  testWidgets('a blocked microphone is explained', (tester) async {
    FakeMic.denied = true;
    await open(tester, tool: 'Tuner');
    await press(tester, 'Start');
    await tester.pump();
    expect(find.textContaining('needs the microphone'), findsOneWidget);
    expect(find.text('Start'), findsOneWidget);
  });

  testWidgets('vibrato scanner reports a real reading', (tester) async {
    await open(tester, tool: 'Vibrato Scanner');
    await press(tester, 'Start');
    FakeMic.last!.hear(Synth()..silence(2));
    await tester.pump();
    expect(find.text('--'), findsNWidgets(4));
    FakeMic.last!.hear(Synth()..tone(660, 2.4, vibratoHz: 5, cents: 25));
    await tester.pump();
    expect(find.text('Vibrato detected'), findsOneWidget);
    expect(find.text('5.0'), findsOneWidget);
    await press(tester, 'Stop');
    expect(find.text('Your last note'), findsOneWidget);
  });

  testWidgets('vibrato scanner fills every section for a straight note', (
    tester,
  ) async {
    await open(tester, tool: 'Vibrato Scanner');
    await press(tester, 'Start');
    FakeMic.last!.hear(Synth()..tone(660, 2.4));
    await tester.pump();
    expect(find.text('No vibrato detected'), findsOneWidget);
    expect(find.text('--'), findsNothing);
    expect(find.text('None'), findsWidgets);
    expect(find.text('Steady'), findsOneWidget);
  });

  testWidgets('fingering chart shows alternates', (tester) async {
    await open(tester, tool: 'Fingering Chart');
    await press(tester, 'A♯4');
    expect(find.text('A♯4 / B♭4'), findsOneWidget);
    expect(find.text('Alternate'), findsOneWidget);
    expect(find.text('Left hand: B♭ thumb key, 1'), findsOneWidget);
    await press(tester, 'High');
    await press(tester, 'C7');
    expect(find.text('Left hand: 1, 2, 3, G♯ key'), findsOneWidget);
  });

  testWidgets('fingering chart plays the chosen note', (tester) async {
    settings.a4.value = 442;
    await open(tester, tool: 'Fingering Chart');
    await press(tester, 'Middle');
    await press(tester, 'Play note');
    expect(FakeNotes.played, [(72, 442.0)]);
    await press(tester, 'A♯5');
    expect(FakeNotes.playing, isFalse);
    await press(tester, 'Play note');
    expect(FakeNotes.played.last, (82, 442.0));
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(FakeNotes.playing, isFalse);
  });

  testWidgets('fingering chart says when sound fails', (tester) async {
    FakeNotes.broken = true;
    await open(tester, tool: 'Fingering Chart');
    await press(tester, 'Play note');
    await tester.pump();
    expect(find.text('Sound could not start on this device.'), findsOneWidget);
  });

  testWidgets('angle check always shows its button', (tester) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1;
    // The last four are a 1280 by 720 window at 150, 200, 300 and 400% zoom.
    for (final size in const [
      Size(1280, 720), Size(390, 844), Size(320, 568), Size(844, 390), //
      Size(853, 480), Size(640, 360), Size(427, 240), Size(320, 180),
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(
        MaterialApp(theme: darkTheme, home: const AnglePage()),
      );
      void visible() {
        expect(tester.takeException(), isNull, reason: '$size');
        final button = tester.getRect(find.byType(FilledButton));
        expect(button.top, greaterThanOrEqualTo(0), reason: '$size');
        expect(button.bottom, lessThanOrEqualTo(size.height), reason: '$size');
        expect(find.text('Start').hitTestable(), findsOneWidget);
      }

      visible();
      await tester.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(0, -400),
        warnIfMissed: false,
      );
      await tester.pump();
      visible();
      await tester.tap(find.text('Start'));
      await tester.pump();
      expect(find.textContaining('could not start'), findsOneWidget);
      visible();
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('angle check picture grows with the window', (tester) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1;
    var last = 0.0;
    for (final size in const [
      Size(853, 480), Size(1280, 720), Size(1470, 843), Size(2560, 1440), //
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(
        MaterialApp(theme: darkTheme, home: const AnglePage()),
      );
      final picture = tester.getSize(find.byType(ClipRRect).first);
      expect(picture.height, greaterThan(last), reason: '$size');
      last = picture.height;
      final page = tester.state<ScrollableState>(find.byType(Scrollable).first);
      expect(page.position.maxScrollExtent, 0, reason: '$size');
    }
  });

  testWidgets('one switch renames accidentals everywhere', (tester) async {
    await open(tester, tool: 'Tuner');
    await press(tester, 'Start');
    FakeMic.last!.hear(Synth()..tone(466.16, 0.5));
    await tester.pump();
    expect(find.text('A♯4'), findsOneWidget);
    await press(tester, 'B♭');
    expect(find.text('B♭4'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Fingering Chart'));
    await tester.pumpAndSettle();
    await press(tester, 'B♭4');
    expect(find.text('B♭4 / A♯4'), findsOneWidget);
    expect(find.text('A♯4'), findsNothing);
  });

  testWidgets('a scale keeps its pitch when its name changes', (tester) async {
    await open(tester, tool: 'Scales Practice', training: true);
    await tester.tap(find.text('C'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('F♯').last);
    await tester.pumpAndSettle();
    expect(find.text('F♯'), findsOneWidget);
    await press(tester, 'B♭');
    expect(find.text('G♭'), findsOneWidget);
    await press(tester, 'Natural minor');
    expect(find.text('F♯'), findsOneWidget);
  });

  testWidgets('scales practice offers practice and test modes', (tester) async {
    await open(tester, tool: 'Scales Practice', training: true);
    await press(tester, 'Test');
    expect(settings.liveMarks.value, isFalse);
  });

  testWidgets('the sharp or flat choice is saved', (tester) async {
    final first = Settings();
    await first.load();
    expect(first.flats.value, isFalse);
    first.flats.value = true;
    await tester.pump();
    final second = Settings();
    await second.load();
    expect(second.flats.value, isTrue);
  });

  testWidgets('scales practice waits for the microphone', (tester) async {
    await open(tester, tool: 'Scales Practice', training: true);
    await press(tester, 'Start');
    await tester.pump();
    expect(find.text('Get ready'), findsOneWidget);
    FakeClicks.last = null;
    FakeMic.last!.hear(Synth()..silence(0.1));
    await tester.pump();
    await tester.pump();
    expect(FakeClicks.last!.playing, isTrue);
    await press(tester, 'Stop');
    expect(FakeMic.last!.stopped, isTrue);
    expect(find.textContaining('Right notes'), findsNothing);
  });
}
