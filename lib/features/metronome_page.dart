import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../app/widgets.dart';
import '../audio/click_player.dart';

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

  /// What the current sound was made with.
  int _playingBpm = 80;
  int? _beat;
  bool _running = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((_) => _showBeat());
    _lifecycle = AppLifecycleListener(
      onHide: () {
        if (_running) _stop();
      },
    );
  }

  @override
  void dispose() {
    _restart?.cancel();
    _ticker.dispose();
    _lifecycle.dispose();
    _player.stop();
    super.dispose();
  }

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

  /// Waits for the slider or button to settle before restarting the sound.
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
    final colors = theme.colorScheme;
    return ToolPage(
      title: 'Metronome',
      fill: true,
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
                          color: i == _beat ? colors.primary : null,
                          border: Border.all(
                            color: i == 0 || i == _beat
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
            ],
          ),
        ),
        const SizedBox(height: 16),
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
        ErrorNote(_error),
      ],
    );
  }
}
