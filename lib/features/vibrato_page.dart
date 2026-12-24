import 'dart:math' as math;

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
        ? 'Hold one long note'
        : 'Press Start and hold a long note';
  }

  static String _swing(double? value, String unit, int digits) => value == null
      ? '--'
      : value == 0
      ? 'None'
      : '±${value.toStringAsFixed(digits)} $unit';

  static String _rate(VibratoResult? r) =>
      r == null ? '--' : r.rate?.toStringAsFixed(1) ?? 'None';

  static String _evenness(VibratoResult? r) => switch (r?.evenness) {
    null when r != null => 'Steady',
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
                        painter: _TracePainter(
                          r?.trace ?? const [],
                          r == null || r.seconds == 0 ? 2 : r.seconds,
                          colors,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _Key(colors.primary, dashed: false),
                      const Text('You'),
                      const SizedBox(width: 20),
                      _Key(colors.onSurfaceVariant, dashed: true),
                      const Text('Ideal'),
                    ],
                  ),
                  const SizedBox(height: 20),
                  pair(
                    Stat('Pulses per second', _rate(r)),
                    Stat('Evenness', _evenness(r)),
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
        ],
      ),
    );
  }
}

/// An even vibrato: 5 pulses a second, 15 cents either side.
const _idealRate = 5.0, _idealCents = 15.0;

void _dashed(Canvas canvas, Path path, Paint paint) {
  for (final metric in path.computeMetrics()) {
    for (var d = 0.0; d < metric.length; d += 10) {
      canvas.drawPath(metric.extractPath(d, d + 6), paint);
    }
  }
}

class _Key extends StatelessWidget {
  const _Key(this.color, {required this.dashed});

  final Color color;
  final bool dashed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: CustomPaint(
      size: const Size(24, 10),
      painter: _KeyPainter(color, dashed),
    ),
  );
}

class _KeyPainter extends CustomPainter {
  const _KeyPainter(this.color, this.dashed);

  final Color color;
  final bool dashed;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = dashed ? 2 : 2.5
      ..style = PaintingStyle.stroke;
    final line = Path()
      ..moveTo(0, size.height / 2)
      ..lineTo(size.width, size.height / 2);
    dashed ? _dashed(canvas, line, paint) : canvas.drawPath(line, paint);
  }

  @override
  bool shouldRepaint(_KeyPainter old) =>
      old.color != color || old.dashed != dashed;
}

class _TracePainter extends CustomPainter {
  const _TracePainter(this.trace, this.seconds, this.colors);

  final List<double> trace;
  final double seconds;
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
    final widest = trace.fold(
      _idealCents * 1.6,
      (m, v) => v.abs() > m ? v.abs() : m,
    );
    double y(double cents) => middle - cents / widest * (middle - 4);

    final ideal = Path();
    const steps = 240;
    for (var i = 0; i <= steps; i++) {
      final x = size.width * i / steps;
      final cents =
          _idealCents *
          math.sin(2 * math.pi * _idealRate * seconds * i / steps);
      i == 0 ? ideal.moveTo(x, y(cents)) : ideal.lineTo(x, y(cents));
    }
    _dashed(
      canvas,
      ideal,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = colors.onSurfaceVariant,
    );

    if (trace.length < 2) return;
    final path = Path();
    for (var i = 0; i < trace.length; i++) {
      final x = size.width * i / (trace.length - 1);
      i == 0 ? path.moveTo(x, y(trace[i])) : path.lineTo(x, y(trace[i]));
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
      old.trace != trace || old.seconds != seconds || old.colors != colors;
}
