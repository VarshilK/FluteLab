import 'package:flutter/material.dart';

import '../app/settings.dart';
import '../app/staff.dart';
import '../app/theme.dart';
import '../app/widgets.dart';
import '../audio/note_player.dart';
import '../data/fingerings.dart';

class FingeringPage extends StatefulWidget {
  const FingeringPage({super.key});

  @override
  State<FingeringPage> createState() => _FingeringPageState();
}

class _FingeringPageState extends State<FingeringPage> {
  final _player = createNotePlayer();
  late final AppLifecycleListener _lifecycle;
  int _index = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onHide: _player.stop);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _player.stop();
    super.dispose();
  }

  void _select(int index) {
    if (index == _index) return;
    _player.stop();
    setState(() => _index = index);
  }

  Future<void> _play() async {
    if (_error != null) setState(() => _error = null);
    try {
      await _player.play(
        fluteNotes[_index].sharp.midi,
        a4: settings.a4.value.toDouble(),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Sound could not start on this device.');
    }
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: settings.flats,
    builder: (context, flats, _) => _page(context, flats),
  );

  Widget _page(BuildContext context, bool flats) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final note = fluteNotes[_index];
    final names = note.names(flats: flats);
    // The top C belongs with the high octave.
    final octave = (_index ~/ 12).clamp(0, 2);
    final first = octave * 12;
    final last = octave == 2 ? fluteNotes.length - 1 : first + 11;
    return ToolPage(
      title: 'Fingering Chart',
      namesNotes: true,
      children: [
        TwoPane(
          left: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedButton(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 0, label: Text('Low')),
                  ButtonSegment(value: 1, label: Text('Middle')),
                  ButtonSegment(value: 2, label: Text('High')),
                ],
                selected: {octave},
                onSelectionChanged: (s) =>
                    _select(s.first * 12 + _index % 12),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (var i = first; i <= last; i++)
                    ChoiceChip(
                      label: Text(fluteNotes[i].written(flats: flats).name),
                      labelStyle: TextStyle(
                        color: i == _index
                            ? colors.onPrimary
                            : colors.onSurface,
                        fontWeight: FontWeight.w600,
                        fontFamilyFallback: const [musicFont],
                      ),
                      selected: i == _index,
                      onSelected: (_) => _select(i),
                    ),
                ],
              ),
            ],
          ),
          right: Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        names.map((n) => n.name).join(' / '),
                        style: theme.textTheme.headlineMedium!.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 130,
                      child: StaffView(notes: names, showNames: false),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _play,
                  icon: const Icon(Icons.volume_up_outlined),
                  label: const Text('Play note'),
                ),
                const SizedBox(height: 8),
                Text(
                  'Computer-made flute sound, A = ${settings.a4.value} Hz',
                  style: TextStyle(color: colors.onSurfaceVariant),
                ),
                ErrorNote(_error),
                const SizedBox(height: 20),
                _Diagram(note.fingering),
                if (note.alternate case final other?) ...[
                  const Divider(height: 40),
                  Text('Alternate', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 12),
                  _Diagram(other),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Diagram extends StatelessWidget {
  const _Diagram(this.fingering);

  final Fingering fingering;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(
          child: AspectRatio(
            aspectRatio: 600 / 190,
            child: CustomPaint(painter: _FlutePainter(fingering.keys, colors)),
          ),
        ),
        const SizedBox(height: 12),
        Text(fingering.describe(left: true)),
        const SizedBox(height: 4),
        Text(fingering.describe(left: false)),
        if (fingering.note case final text?) ...[
          const SizedBox(height: 8),
          Text(text, style: TextStyle(color: colors.onSurfaceVariant)),
        ],
      ],
    );
  }
}

class _FlutePainter extends CustomPainter {
  const _FlutePainter(this.keys, this.colors);

  final Set<FluteKey> keys;
  final ColorScheme colors;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 600);
    Paint stroke(Color color) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..color = color;
    canvas.drawRRect(
      RRect.fromLTRBR(4, 62, 596, 108, const Radius.circular(10)),
      stroke(colors.outline),
    );

    void label(String text, double x, double y) {
      final t = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: colors.onSurfaceVariant,
            fontFamilyFallback: const [musicFont],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      t.paint(canvas, Offset(x - t.width / 2, y - t.height / 2));
    }

    void draw(
      FluteKey key,
      double x,
      double y,
      double width,
      double height,
      String text,
      double textY,
    ) {
      final pressed = keys.contains(key);
      final shape = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(x, y), width: width, height: height),
        Radius.circular(height / 2),
      );
      canvas.drawRRect(
        shape,
        Paint()..color = pressed ? colors.primary : colors.surface,
      );
      canvas.drawRRect(
        shape,
        stroke(pressed ? colors.primary : colors.outline),
      );
      label(text, x, textY);
    }

    void round(FluteKey key, double x, String text) =>
        draw(key, x, 85, 40, 40, text, 40);
    void lever(FluteKey key, double x, double width, String text) =>
        draw(key, x, 138, width, 26, text, 172);

    label('Left hand', 130, 14);
    label('Right hand', 372, 14);
    round(FluteKey.l1, 50, '1');
    round(FluteKey.l2, 110, '2');
    round(FluteKey.l3, 160, '3');
    draw(FluteKey.gSharp, 216, 85, 34, 24, 'G♯', 40);
    round(FluteKey.r1, 300, '1');
    round(FluteKey.r2, 372, '2');
    round(FluteKey.r3, 444, '3');
    lever(FluteKey.thumbFlat, 48, 52, 'B♭');
    lever(FluteKey.thumb, 124, 70, 'Thumb');
    lever(FluteKey.trillD, 336, 26, 'D tr');
    lever(FluteKey.trillDSharp, 408, 26, 'D♯ tr');
    lever(FluteKey.eFlat, 490, 34, 'E♭');
    lever(FluteKey.cSharp, 532, 34, 'C♯');
    lever(FluteKey.lowC, 574, 34, 'C');
  }

  @override
  bool shouldRepaint(_FlutePainter old) =>
      old.keys != keys || old.colors != colors;
}
