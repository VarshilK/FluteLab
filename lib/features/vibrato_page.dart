import 'package:flutter/material.dart';

import '../app/widgets.dart';
import '../audio/mic.dart';
import '../audio/pitch.dart';
import '../audio/vibrato.dart';

class VibratoPage extends StatefulWidget {
  const VibratoPage({super.key});

  @override
  State<VibratoPage> createState() => _VibratoPageState();
}

class _VibratoPageState extends State<VibratoPage> {
  late final MicSession _mic;
  VibratoState _live = VibratoState.listening;

  /// Kept after the note ends so it can be read.
  VibratoResult? _last;

  @override
  void initState() {
    super.initState();
    _mic = MicSession(onStopped: () => _live = VibratoState.listening);
  }

  @override
  void dispose() {
    _mic.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() => _last = null);
    final tracker = PitchTracker(sampleRate: micSampleRate);
    final readings = <PitchReading>[];
    var analysed = 0.0;
    await _mic.start((bytes) {
      readings.addAll(tracker.addBytes(bytes));
      if (readings.isEmpty || readings.last.time - analysed < 0.15) return;
      analysed = readings.last.time;
      readings.removeWhere((r) => r.time < analysed - 3);
      final result = analyseVibrato(readings, sampleRate: micSampleRate);
      if (!mounted) return;
      setState(() {
        _live = result.state;
        if (result.state != VibratoState.listening) _last = result;
      });
    });
  }

  String get _status {
    if (_mic.active && _live != VibratoState.listening) {
      return _live == VibratoState.vibrato
          ? 'Vibrato detected'
          : 'No vibrato detected';
    }
    if (_last != null) return 'Your last note';
    return _mic.active
        ? 'Hold one note for at least two seconds'
        : 'Press Start and hold a long note';
  }

  static String _swing(double? value, String unit, int digits) => value == null
      ? '--'
      : value == 0
      ? 'None'
      : '±${value.toStringAsFixed(digits)} $unit';

  static String _evenness(double? value) => switch (value) {
    null => '--',
    >= 0.85 => 'Even',
    >= 0.7 => 'Fairly even',
    _ => 'Uneven',
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final r = _last;
    Widget pair(Stat a, Stat b) => Row(
      children: [
        Expanded(child: a),
        Expanded(child: b),
      ],
    );
    return ListenableBuilder(
      listenable: _mic,
      builder: (context, _) => ToolPage(
        title: 'Vibrato Scanner',
        fill: true,
        children: [
          Expanded(
            child: Panel(
              child: Column(
                children: [
                  Text(
                    _status,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleLarge!.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 140),
                      width: double.infinity,
                      child: CustomPaint(
                        painter: _TracePainter(r?.trace ?? const [], colors),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  pair(
                    Stat(
                      'Pulses per second',
                      r?.rate?.toStringAsFixed(1) ?? '--',
                    ),
                    Stat('Evenness', _evenness(r?.evenness)),
                  ),
                  const SizedBox(height: 16),
                  pair(
                    Stat('Pitch swing', _swing(r?.cents, 'cents', 0)),
                    Stat('Loudness swing', _swing(r?.loudnessDb, 'dB', 1)),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          StartButton(
            running: _mic.active,
            onPressed: _mic.active ? _mic.stop : _start,
          ),
          ErrorNote(_mic.error),
          const SizedBox(height: 16),
          Text(
            'Flute vibrato is often around 4 to 6 pulses per second. '
            'The right speed depends on the music.',
            textAlign: TextAlign.center,
            style: TextStyle(color: colors.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

/// Pitch over the last two seconds, around the centre of the note.
class _TracePainter extends CustomPainter {
  const _TracePainter(this.trace, this.colors);

  final List<double> trace;
  final ColorScheme colors;

  @override
  void paint(Canvas canvas, Size size) {
    final middle = size.height / 2;
    canvas.drawLine(
      Offset(0, middle),
      Offset(size.width, middle),
      Paint()
        ..color = colors.outline
        ..strokeWidth = 1,
    );
    if (trace.length < 2) return;
    final widest = trace.fold(25.0, (m, v) => v.abs() > m ? v.abs() : m);
    final path = Path();
    for (var i = 0; i < trace.length; i++) {
      final x = size.width * i / (trace.length - 1);
      final y = middle - trace[i] / widest * (middle - 4);
      i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round
        ..color = colors.primary,
    );
  }

  @override
  bool shouldRepaint(_TracePainter old) =>
      old.trace != trace || old.colors != colors;
}
