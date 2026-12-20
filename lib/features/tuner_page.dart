import 'package:flutter/material.dart';

import '../app/settings.dart';
import '../app/theme.dart';
import '../app/widgets.dart';
import '../audio/mic.dart';
import '../audio/pitch.dart';

class TunerPage extends StatefulWidget {
  const TunerPage({super.key});

  @override
  State<TunerPage> createState() => _TunerPageState();
}

class _TunerPageState extends State<TunerPage> {
  late final MicSession _mic;
  final _recent = <PitchReading>[];

  @override
  void initState() {
    super.initState();
    _mic = MicSession(onStopped: () => setState(_recent.clear));
  }

  @override
  void dispose() {
    _mic.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    final tracker = PitchTracker(sampleRate: micSampleRate);
    await _mic.start((bytes) {
      final readings = tracker.addBytes(bytes);
      if (readings.isEmpty || !mounted) return;
      setState(() {
        _recent
          ..addAll(readings)
          ..removeWhere((r) => r.time < readings.last.time - 0.12);
      });
    });
  }

  /// The middle of the last few readings, or null without a clear note.
  double? get _hz {
    final heard = [for (final r in _recent) ?r.hz];
    if (heard.length < 4 || heard.length < _recent.length / 2) return null;
    return median(heard);
  }

  String _verdict(double? cents) {
    if (cents == null) {
      return _mic.active
          ? 'No note detected'
          : 'Press Start and play a long note';
    }
    final off = cents.abs();
    if (off <= 5) return 'In tune';
    final direction = cents > 0 ? 'sharp' : 'flat';
    final amount = '${off.round()} cents $direction';
    return off <= 15 ? 'Close, $amount' : amount;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final a4 = settings.a4.value;
    final hz = _hz;
    final midi = hz == null ? null : hzToMidi(hz, a4: a4.toDouble());
    final cents = midi == null ? null : (midi - midi.round()) * 100;
    final color = switch (cents?.abs()) {
      null => colors.onSurfaceVariant,
      <= 5 => colors.good,
      <= 15 => colors.caution,
      _ => colors.bad,
    };
    return ListenableBuilder(
      listenable: Listenable.merge([_mic, settings.flats]),
      builder: (context, _) => ToolPage(
        title: 'Tuner',
        namesNotes: true,
        fill: true,
        children: [
          Expanded(
            child: Panel(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  Column(
                    children: [
                      Text(
                        midi == null
                            ? '--'
                            : midiName(
                                midi.round(),
                                flats: settings.flats.value,
                              ),
                        style: theme.textTheme.displayLarge!.copyWith(
                          fontSize: 104,
                          fontWeight: FontWeight.w700,
                          color: midi == null ? colors.onSurfaceVariant : null,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _verdict(cents),
                        style: theme.textTheme.titleMedium!.copyWith(
                          color: color,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    height: 64,
                    width: double.infinity,
                    child: CustomPaint(
                      painter: _GaugePainter(cents, color, colors),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Stat(
                          'Pitch',
                          hz == null ? '-- Hz' : '${hz.toStringAsFixed(1)} Hz',
                        ),
                      ),
                      Expanded(child: Stat('Reference A', '$a4 Hz')),
                    ],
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

/// 50 cents flat to 50 cents sharp, with the in-tune zone marked.
class _GaugePainter extends CustomPainter {
  const _GaugePainter(this.cents, this.color, this.colors);

  final double? cents;
  final Color color;
  final ColorScheme colors;

  @override
  void paint(Canvas canvas, Size size) {
    double at(double c) => 12 + (c + 50) / 100 * (size.width - 24);
    const y = 28.0;
    canvas.drawRRect(
      RRect.fromLTRBR(at(-5), y - 14, at(5), y + 14, const Radius.circular(6)),
      Paint()..color = colors.good.withValues(alpha: 0.25),
    );
    final line = Paint()
      ..color = colors.outline
      ..strokeWidth = 2;
    canvas.drawLine(Offset(at(-50), y), Offset(at(50), y), line);
    for (var c = -50; c <= 50; c += 10) {
      final h = c % 50 == 0 ? 10.0 : 5.0;
      final x = at(c.toDouble());
      canvas.drawLine(Offset(x, y - h), Offset(x, y + h), line);
    }
    for (final (c, text) in [(-50, '-50'), (0, '0'), (50, '+50')]) {
      final label = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 12,
            color: colors.onSurfaceVariant,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final x = at(c.toDouble()) - label.width / 2;
      label.paint(canvas, Offset(x.clamp(0, size.width - label.width), y + 18));
    }
    if (cents case final c?) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(at(c), y), width: 6, height: 44),
          const Radius.circular(3),
        ),
        Paint()..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_GaugePainter old) =>
      old.cents != cents || old.colors != colors;
}
