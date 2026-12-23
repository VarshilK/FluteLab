import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/scales.dart';
import 'theme.dart';

const _gap = 9.0;
const _clefWidth = 44.0;

class StaffView extends StatelessWidget {
  const StaffView({
    super.key,
    required this.notes,
    this.colors = const {},
    this.current,
    this.showNames = true,
    this.keySignature = 0,
  });

  final List<WrittenNote> notes;

  final Map<int, Color> colors;
  final int? current;
  final bool showNames;

  /// Sharps (positive) or flats (negative) after the clef.
  final int keySignature;

  double get _start => _clefWidth + keySignature.abs() * 10;

  @override
  Widget build(BuildContext context) {
    final steps = notes.map((n) => n.staffStep);
    final above = math.max(0, steps.reduce(math.max) - 8) * _gap / 2 + 22;
    final below = math.max(0, -steps.reduce(math.min)) * _gap / 2 + 24;
    final rowHeight = above + 4 * _gap + below + (showNames ? 18 : 0);
    return LayoutBuilder(
      builder: (context, box) {
        final perRow = math.max(1, ((box.maxWidth - _start) / 38).floor());
        final rows = (notes.length / perRow).ceil();
        return Semantics(
          label: 'Notes: ${notes.map((n) => n.name).join(', ')}',
          child: CustomPaint(
            size: Size(box.maxWidth, rows * rowHeight),
            painter: _StaffPainter(
              this,
              Theme.of(context).colorScheme,
              perRow,
              above,
              rowHeight,
            ),
          ),
        );
      },
    );
  }
}

class _StaffPainter extends CustomPainter {
  const _StaffPainter(
    this.view,
    this.scheme,
    this.perRow,
    this.above,
    this.rowHeight,
  );

  final StaffView view;
  final ColorScheme scheme;
  final int perRow;
  final double above, rowHeight;

  Paint get _line => Paint()
    ..color = scheme.onSurfaceVariant
    ..strokeWidth = 1;

  @override
  void paint(Canvas canvas, Size size) {
    final rows = (view.notes.length / perRow).ceil();
    final start = view._start;
    final slot = (size.width - start) / perRow;
    double bottom(int row) => row * rowHeight + above + 4 * _gap;
    double x(int i) => start + (i % perRow + 0.5) * slot;

    if (view.current case final i?) {
      final top = (i ~/ perRow) * rowHeight;
      canvas.drawRRect(
        RRect.fromLTRBR(
          x(i) - 18,
          top + 2,
          x(i) + 18,
          top + rowHeight - 1,
          const Radius.circular(8),
        ),
        Paint()..color = scheme.primaryContainer,
      );
    }
    for (var row = 0; row < rows; row++) {
      for (var i = 0; i < 5; i++) {
        final y = bottom(row) - i * _gap;
        canvas.drawLine(Offset(0, y), Offset(size.width, y), _line);
      }
      _glyph(canvas, '𝄞', 4 * _gap, 20, bottom(row) - _gap, scheme.onSurface);
      final key = view.keySignature;
      const sharpSteps = [8, 5, 9, 6, 4, 7, 3],
          flatSteps = [3, 7, 4, 6, 2, 5, 1];
      for (var k = 0; k < key.abs(); k++) {
        final step = (key > 0 ? sharpSteps : flatSteps)[k];
        _glyph(
          canvas,
          key > 0 ? '♯' : '♭',
          20,
          _clefWidth + 2 + k * 10,
          bottom(row) - step * _gap / 2,
          scheme.onSurface,
        );
      }
    }
    for (var i = 0; i < view.notes.length; i++) {
      final row = i ~/ perRow;
      _note(canvas, i, x(i), bottom(row), (row + 1) * rowHeight);
    }
  }

  void _note(Canvas canvas, int i, double x, double bottom, double end) {
    final note = view.notes[i];
    final step = note.staffStep;
    final y = bottom - step * _gap / 2;
    final color = view.colors[i] ?? scheme.onSurface;
    void ledger(int s) {
      final at = bottom - s * _gap / 2;
      canvas.drawLine(Offset(x - 9, at), Offset(x + 9, at), _line);
    }

    for (var s = -2; s >= step; s -= 2) {
      ledger(s);
    }
    for (var s = 10; s <= step; s += 2) {
      ledger(s);
    }
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.5;
    canvas.save();
    canvas.translate(x, y);
    canvas.rotate(-0.35);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 12, height: 8.5),
      paint,
    );
    canvas.restore();
    final up = step < 4;
    final stem = x + (up ? 5.3 : -5.3);
    canvas.drawLine(Offset(stem, y), Offset(stem, y + (up ? -28 : 28)), paint);
    if (note.accidental != 0 &&
        note.accidental != keyAccidental(view.keySignature, note.letter)) {
      _glyph(canvas, note.accidental > 0 ? '♯' : '♭', 20, x - 14, y, color);
    }
    if (view.showNames) {
      final text = TextPainter(
        text: TextSpan(
          text: note.pitchName,
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 12,
            color: view.colors[i] ?? scheme.onSurfaceVariant,
            fontWeight: FontWeight.w600,
            fontFamilyFallback: const [musicFont],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      text.paint(canvas, Offset(x - text.width / 2, end - 18));
    }
  }

  void _glyph(
    Canvas canvas,
    String symbol,
    double size,
    double x,
    double y,
    Color color,
  ) {
    final text = TextPainter(
      text: TextSpan(
        text: symbol,
        style: TextStyle(fontFamily: musicFont, fontSize: size, color: color),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final baseline = text.computeDistanceToActualBaseline(
      TextBaseline.alphabetic,
    );
    final raised = symbol == '𝄞' ? 0 : 0.36 * size;
    text.paint(canvas, Offset(x - text.width / 2, y - baseline + raised));
  }

  @override
  bool shouldRepaint(_StaffPainter old) => true;
}
