import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../app/settings.dart';
import '../app/staff.dart';
import '../app/theme.dart';
import '../app/widgets.dart';
import '../audio/click_player.dart';
import '../audio/clicks.dart';
import '../audio/mic.dart';
import '../audio/pitch.dart';
import '../audio/scale_grader.dart';
import '../coach/coach.dart';
import '../data/scales.dart';

class ScalesPage extends StatefulWidget {
  const ScalesPage({super.key});

  @override
  State<ScalesPage> createState() => _ScalesPageState();
}

class _ScalesPageState extends State<ScalesPage>
    with SingleTickerProviderStateMixin {
  static const _countIn = 4;

  late final MicSession _mic;
  late final Ticker _ticker;
  final _player = createClickPlayer();

  ScaleType _type = ScaleType.major;
  (int, int) _tonic = (0, 0);
  int _octaves = 1;
  int _bpm = 60;
  bool _clicks = false;

  late List<WrittenNote> _scale = _build();
  List<NoteGrade>? _grades;

  /// Grades shown on the staff, by note.
  Map<int, NoteGrade> _marks = const {};
  bool _ownPulse = false;
  String? _soundError;

  // One take. Times are in seconds on [_clock].
  final _clock = Stopwatch();
  var _tracker = PitchTracker();
  var _envelope = Envelope();
  final _readings = <PitchReading>[];
  int _bytes = 0;
  double? _micZero;
  double? _clickStart;
  double _marked = 0;

  /// Beats since the first note was due; negative during the count-in.
  int? _beat;

  double get _beatSeconds => 60 / _bpm;
  double get _now => _clock.elapsedMicroseconds / 1e6;

  List<WrittenNote> _build() =>
      buildScale(_tonic, _type, octaves: _octaves, descend: true);

  @override
  void initState() {
    super.initState();
    settings.flats.addListener(_renamed);
    _mic = MicSession(onStopped: _cancel);
    _ticker = createTicker((_) => _tick());
  }

  @override
  void dispose() {
    settings.flats.removeListener(_renamed);
    _ticker.dispose();
    _mic.dispose();
    _player.stop();
    super.dispose();
  }

  List<(int, int)> get _keys => tonicsFor(_type, flats: settings.flats.value);

  /// Keeps the same key when only its name changes.
  void _respell() {
    int pitch((int, int) t) => WrittenNote(t.$1, t.$2, 4).midi;
    _tonic = _keys.firstWhere((t) => pitch(t) == pitch(_tonic));
    _scale = _build();
  }

  void _renamed() => setState(_respell);

  void _choose(VoidCallback change) => setState(() {
    change();
    _respell();
    _grades = null;
    _marks = const {};
  });

  Future<void> _start() async {
    _tracker = PitchTracker(sampleRate: micSampleRate);
    _envelope = Envelope(sampleRate: micSampleRate);
    _readings.clear();
    _bytes = 0;
    _micZero = null;
    _clickStart = null;
    _beat = null;
    _marked = 0;
    setState(() {
      _grades = null;
      _marks = const {};
      _soundError = null;
    });
    _clock
      ..reset()
      ..start();
    // Begin the count-in only once the microphone is really delivering sound.
    final heard = Completer<void>();
    final started = await _mic.start((bytes) {
      _bytes += bytes.length;
      final zero = _now - _bytes / 2 / micSampleRate;
      if (_micZero == null || zero < _micZero!) _micZero = zero;
      _readings.addAll(_tracker.addBytes(bytes));
      _envelope.addBytes(bytes);
      if (!heard.isCompleted) heard.complete();
    });
    if (!started || !mounted) return;
    try {
      await heard.future.timeout(const Duration(seconds: 5));
      if (!mounted || !_mic.active) return;
      await _player.play(
        bpm: _bpm.toDouble(),
        beats: _countIn + (_clicks ? _scale.length : 0),
        accentEvery: _clicks ? _countIn + _scale.length : _countIn,
        loop: false,
      );
    } catch (_) {
      if (!mounted) return;
      _mic.stop();
      setState(() => _soundError = 'The count-in could not start. Try again.');
      return;
    }
    if (!mounted || !_mic.active) return;
    _clickStart = _now;
    _ticker.start();
  }

  void _tick() {
    final beat = ((_now - _clickStart!) / _beatSeconds).floor() - _countIn;
    if (beat != _beat) setState(() => _beat = beat);
    // One extra beat lets the last note ring.
    if (beat > _scale.length) {
      _finish();
    } else if (settings.liveMarks.value && beat >= 0 && _now - _marked > 0.1) {
      _marked = _now;
      _markLive();
    }
  }

  void _cancel() {
    _ticker.stop();
    _player.stop();
    _clock.stop();
    _beat = null;
    _clickStart = null;
  }

  double get _clicksAt => _clickStart! - _micZero!;
  double get _firstNote => _clicksAt + _countIn * _beatSeconds;

  double? _soundDelay() => findClickDelay(_envelope, [
    for (var i = 0; i < _countIn; i++) _clicksAt + i * _beatSeconds,
  ]);

  void _markLive() {
    final marks = gradeSoFar(
      readings: _readings,
      scale: _scale,
      start: _firstNote,
      beat: _beatSeconds,
      now: _now - _micZero!,
      delay: _soundDelay(),
      a4: settings.a4.value.toDouble(),
    );
    setState(() => _marks = marks);
  }

  void _finish() {
    final delay = _soundDelay();
    final take = gradeTake(
      readings: _readings,
      scale: _scale,
      start: _firstNote,
      beat: _beatSeconds,
      delay: delay,
      a4: settings.a4.value.toDouble(),
    );
    lastPractice.value = _result(take.grades);
    _mic.stop();
    setState(() {
      _grades = take.grades;
      _marks = take.grades.asMap();
      _ownPulse = delay == null && take.grades.any((g) => g.rightNote);
    });
  }

  /// What the student can attach to a coach question.
  PracticeResult _result(List<NoteGrade> grades) {
    final right = grades.where((g) => g.rightNote).length;
    final key = WrittenNote(_tonic.$1, _tonic.$2, 4).pitchName;
    final title =
        '$key ${_type.label.toLowerCase()}, '
        '$right of ${grades.length} right';
    return PracticeResult(
      title,
      [
        '$title at $_bpm BPM',
        for (final (i, g) in grades.indexed)
          if (_Results._issue(g) case final text?) '${_scale[i].name}: $text',
      ].join('\n'),
    );
  }

  Map<int, Color> _noteColors(ColorScheme colors) => {
    for (final MapEntry(key: i, value: g) in _marks.entries)
      i: switch (g.status) {
        NoteStatus.correct =>
          g.cents!.abs() > 15 ? colors.caution : colors.good,
        NoteStatus.early || NoteStatus.late => colors.caution,
        _ => colors.bad,
      },
  };

  /// What was wrong with the latest marked note, for showing during a take.
  String get _latest {
    if (_marks.isEmpty) return '';
    final i = _marks.keys.reduce((a, b) => a > b ? a : b);
    return '${_scale[i].name}: ${_Results._issue(_marks[i]!) ?? 'good'}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return ListenableBuilder(
      listenable: _mic,
      builder: (context, _) {
        final running = _mic.active;
        final beat = _beat;
        final take = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (running) ...[
                    Text(
                      beat == null
                          ? 'Get ready'
                          : beat < 0
                          ? '${beat + _countIn + 1}'
                          : 'Play',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.displaySmall!.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colors.primary,
                      ),
                    ),
                    if (settings.liveMarks.value)
                      Text(_latest, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                  ],
                  StaffView(
                    notes: _scale,
                    colors: _noteColors(colors),
                    current: beat != null && beat >= 0 && beat < _scale.length
                        ? beat
                        : null,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            StartButton(
              running: running,
              onPressed: running ? _mic.stop : _start,
            ),
            ErrorNote(_mic.error ?? _soundError),
            if (_grades case final grades?) ...[
              const SizedBox(height: 16),
              _Results(grades, _scale, ownPulse: _ownPulse),
            ],
          ],
        );
        return ToolPage(
          title: 'Scales Practice',
          namesNotes: true,
          children: [
            if (running) take else TwoPane(left: _options(), right: take),
          ],
        );
      },
    );
  }

  Widget _options() {
    Widget row(String label, Widget control) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 16,
        runSpacing: 6,
        children: [Text(label), control],
      ),
    );
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          row(
            'Mode',
            SegmentedButton(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: true, label: Text('Practice')),
                ButtonSegment(value: false, label: Text('Test')),
              ],
              selected: {settings.liveMarks.value},
              onSelectionChanged: (s) =>
                  setState(() => settings.liveMarks.value = s.first),
            ),
          ),
          Text(
            settings.liveMarks.value
                ? 'See your marks as you play.'
                : 'See your marks only at the end.',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          row(
            'Key',
            DropdownButton(
              value: _tonic,
              items: [
                for (final t in _keys)
                  DropdownMenuItem(
                    value: t,
                    child: Text(WrittenNote(t.$1, t.$2, 4).pitchName),
                  ),
              ],
              onChanged: (t) => _choose(() => _tonic = t!),
            ),
          ),
          row(
            'Scale',
            SegmentedButton(
              showSelectedIcon: false,
              segments: [
                for (final t in ScaleType.values)
                  ButtonSegment(value: t, label: Text(t.label)),
              ],
              selected: {_type},
              onSelectionChanged: (s) => _choose(() => _type = s.first),
            ),
          ),
          row(
            'Octaves',
            SegmentedButton(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 1, label: Text('1')),
                ButtonSegment(value: 2, label: Text('2')),
              ],
              selected: {_octaves},
              onSelectionChanged: (s) => _choose(() => _octaves = s.first),
            ),
          ),
          const SizedBox(height: 6),
          Text('Tempo: $_bpm BPM, one note per beat'),
          Slider(
            min: 40,
            max: 160,
            value: _bpm.toDouble(),
            semanticFormatterCallback: (v) => '${v.round()} BPM',
            onChanged: (v) => _choose(() => _bpm = v.round()),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Click while playing'),
            subtitle: const Text('Use headphones'),
            value: _clicks,
            onChanged: (v) => setState(() => _clicks = v),
          ),
        ],
      ),
    );
  }
}

class _Results extends StatelessWidget {
  const _Results(this.grades, this.scale, {required this.ownPulse});

  final List<NoteGrade> grades;
  final List<WrittenNote> scale;
  final bool ownPulse;

  static String _heard(NoteGrade g) =>
      midiName(g.playedMidi!, flats: settings.flats.value);

  /// What to say about a note, or null when nothing needs fixing.
  static String? _issue(NoteGrade g) {
    final ms = ((g.offset ?? 0).abs() * 1000).round();
    final parts = [
      switch (g.status) {
        NoteStatus.correct => null,
        NoteStatus.early => 'early by $ms ms',
        NoteStatus.late => 'late by $ms ms',
        NoteStatus.wrongOctave => 'wrong octave, heard ${_heard(g)}',
        NoteStatus.wrongNote => 'heard ${_heard(g)}',
        NoteStatus.missed => 'not heard',
      },
      if (g.cents case final c? when c.abs() > 15)
        '${c.abs().round()} cents ${c > 0 ? 'sharp' : 'flat'}',
    ].nonNulls;
    return parts.isEmpty ? null : parts.join(', ');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = grades.length;
    final right = grades.where((g) => g.rightNote).length;
    final onTime = grades.where((g) => g.status == NoteStatus.correct).length;
    final inTune = grades
        .where((g) => g.cents != null && g.cents!.abs() <= 15)
        .length;
    final issues = [
      for (var i = 0; i < total; i++)
        if (_issue(grades[i]) case final text?) (i, text),
    ];
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Stat('Right notes', '$right of $total')),
              Expanded(child: Stat('On time', '$onTime of $total')),
              Expanded(child: Stat('In tune', '$inTune of $total')),
            ],
          ),
          const SizedBox(height: 20),
          Text(practiceTip(grades, scale), style: theme.textTheme.titleMedium),
          if (ownPulse) ...[
            const SizedBox(height: 8),
            Text(
              'The count-in was not heard by the microphone, so timing is '
              'judged against your own steady beat.',
              style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
            ),
          ],
          if (issues.isNotEmpty && right > 0) ...[
            const Divider(height: 32),
            for (final (i, text) in issues)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Text('Note ${i + 1}, ${scale[i].name}: $text'),
              ),
          ],
        ],
      ),
    );
  }
}
