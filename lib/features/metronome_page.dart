import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../app/metronome_settings.dart';
import '../app/settings.dart';
import '../app/theme.dart';
import '../app/widgets.dart';
import '../audio/click_player.dart';

/// The Italian tempo name, using the ranges printed on most metronomes.
String tempoName(int bpm) => switch (bpm) {
  < 40 => 'Grave',
  < 60 => 'Largo',
  < 66 => 'Larghetto',
  < 76 => 'Adagio',
  < 108 => 'Andante',
  < 120 => 'Moderato',
  < 168 => 'Allegro',
  < 200 => 'Presto',
  _ => 'Prestissimo',
};

class MetronomePage extends StatefulWidget {
  const MetronomePage({super.key});

  @override
  State<MetronomePage> createState() => _MetronomePageState();
}

class _MetronomePageState extends State<MetronomePage>
    with SingleTickerProviderStateMixin {
  static const _min = 30, _max = 300;

  final _player = createClickPlayer();
  late final Ticker _ticker;
  late final AppLifecycleListener _lifecycle;
  final _tapClock = Stopwatch()..start();
  final _taps = <int>[];
  Timer? _restart;
  int _bpm = 80;
  int _beats = 4;

  int _playingBpm = 80;
  int? _beat;
  bool _running = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((_) => _showBeat());
    settings.clickSound.addListener(_change);
    settings.clickVolume.addListener(_setVolume);
    settings.beatColors.addListener(_redraw);
    _lifecycle = AppLifecycleListener(
      onHide: () {
        if (_running) _stop();
      },
    );
  }

  @override
  void dispose() {
    settings.clickSound.removeListener(_change);
    settings.clickVolume.removeListener(_setVolume);
    settings.beatColors.removeListener(_redraw);
    _restart?.cancel();
    _ticker.dispose();
    _lifecycle.dispose();
    _player.stop();
    super.dispose();
  }

  // Hearing is not linear: squaring makes the slider feel even.
  double get _volume =>
      math.pow(settings.clickVolume.value / 100, 2).toDouble();

  void _setVolume() => _player.setVolume(_volume);

  void _redraw() => setState(() {});

  void _showBeat() {
    final at = _player.position;
    if (at == null) return;
    final beat = (at.inMicroseconds * _playingBpm / 60e6).floor() % _beats;
    if (beat != _beat) setState(() => _beat = beat);
  }

  Future<void> _play() async {
    _playingBpm = _bpm;
    try {
      await _player.play(
        bpm: _bpm.toDouble(),
        beats: _beats,
        accentEvery: _beats,
        loop: true,
        sound: settings.clickSound.value,
        volume: _volume,
      );
    } catch (_) {
      if (!mounted) return;
      _stop();
      setState(() => _error = 'Sound could not start on this device.');
    }
  }

  void _start() {
    setState(() {
      _running = true;
      _error = null;
    });
    _ticker.start();
    _play();
  }

  void _stop() {
    _restart?.cancel();
    _ticker.stop();
    _player.stop();
    setState(() {
      _running = false;
      _beat = null;
    });
  }

  void _change({int? bpm, int? beats}) {
    setState(() {
      _bpm = (bpm ?? _bpm).clamp(_min, _max);
      _beats = beats ?? _beats;
    });
    if (!_running) return;
    _restart?.cancel();
    _restart = Timer(const Duration(milliseconds: 200), _play);
  }

  void _tap() {
    final now = _tapClock.elapsedMilliseconds;
    if (_taps.isNotEmpty && now - _taps.last > 2200) _taps.clear();
    _taps.add(now);
    if (_taps.length > 6) _taps.removeAt(0);
    if (_taps.length < 2 || now == _taps.first) return;
    _change(bpm: (60000 * (_taps.length - 1) / (now - _taps.first)).round());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final beat = _beat;
    final flash = beat != null && settings.beatColors.value
        ? theme.colorScheme.beats[beat % theme.colorScheme.beats.length]
        : null;
    if (flash == null) return _page(theme);
    final on = StatusColors.textOn(flash);
    final dark = on == Colors.white;
    final flashTheme = buildTheme(
      theme.colorScheme.copyWith(
        brightness: dark ? Brightness.dark : Brightness.light,
        primary: on,
        onPrimary: flash,
        primaryContainer: on.withValues(alpha: 0.2),
        onPrimaryContainer: on,
        surface: flash,
        onSurface: on,
        onSurfaceVariant: on,
        outline: on,
        outlineVariant: on.withValues(alpha: 0.4),
      ),
      flash,
    );
    return Theme(data: flashTheme, child: _page(flashTheme));
  }

  Widget _page(ThemeData theme) {
    final colors = theme.colorScheme;
    final beat = _beat;
    return ToolPage(
      title: 'Metronome',
      fill: true,
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_error != null) ...[
            Flexible(child: SingleChildScrollView(child: ErrorNote(_error))),
            const SizedBox(height: 12),
          ],
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _tap,
                  child: const Text('Tap tempo'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: StartButton(
                  running: _running,
                  onPressed: _running ? _stop : _start,
                ),
              ),
            ],
          ),
        ],
      ),
      children: [
        Expanded(
          child: Panel(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < _beats; i++)
                      Container(
                        width: 24,
                        height: 24,
                        margin: const EdgeInsets.symmetric(horizontal: 7),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i == beat ? colors.primary : null,
                          border: Border.all(
                            color: i == beat || i == 0
                                ? colors.primary
                                : colors.outline,
                            width: 2,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton.outlined(
                      tooltip: 'Slower',
                      onPressed: () => _change(bpm: _bpm - 1),
                      icon: const Icon(Icons.remove),
                    ),
                    Expanded(
                      child: Column(
                        children: [
                          FittedBox(
                            child: Text(
                              '$_bpm',
                              style: theme.textTheme.displayLarge!.copyWith(
                                fontSize: 88,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Text(
                            'BPM',
                            style: TextStyle(color: colors.onSurfaceVariant),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            tempoName(_bpm),
                            style: theme.textTheme.titleLarge!.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton.outlined(
                      tooltip: 'Faster',
                      onPressed: () => _change(bpm: _bpm + 1),
                      icon: const Icon(Icons.add),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Slider(
                  min: _min.toDouble(),
                  max: _max.toDouble(),
                  value: _bpm.toDouble(),
                  semanticFormatterCallback: (v) => '${v.round()} BPM',
                  onChanged: (v) => _change(bpm: v.round()),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Beats per measure'),
              const SizedBox(height: 10),
              SegmentedButton(
                showSelectedIcon: false,
                segments: [
                  for (final n in [2, 3, 4, 5, 6])
                    ButtonSegment(value: n, label: Text('$n')),
                ],
                selected: {_beats},
                onSelectionChanged: (s) => _change(beats: s.first),
              ),
              const SizedBox(height: 8),
              const Row(
                children: [
                  Text('Volume'),
                  SizedBox(width: 16),
                  Expanded(child: ClickVolumeSlider()),
                ],
              ),
              _row('Sound', const ClickSoundPicker()),
              _row('Change color on each click', const BeatColorsSwitch()),
            ],
          ),
        ),
      ],
    );
  }

  Widget _row(String label, Widget control) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: 16,
    runSpacing: 6,
    children: [Text(label), control],
  );
}
