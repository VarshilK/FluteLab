import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/widgets.dart';

import 'pdf_sheet.dart';

class SheetPiece {
  SheetPiece({
    required this.title,
    required this.bytes,
    required this.pages,
    this.autoFlip = true,
    required this.repeats,
    this.beatsPerMeasure = 4,
    this.measures = 0,
    this.bpm = 80,
  });

  final String title;
  final Uint8List bytes;
  final int pages;

  /// Whether the student asked for pages to flip by themselves.
  final bool autoFlip;

  /// Repeats, D.S., D.C. or a coda make the page order unpredictable, so such
  /// pieces are only flipped by hand.
  final bool repeats;
  final int beatsPerMeasure;
  final int measures;
  int bpm;
  int lastPage = 0;

  static const minBpm = 30, maxBpm = 240;

  bool get canAutoFlip => autoFlip && !repeats && measures > 0;

  /// How long each page lasts, taking the measures as spread evenly.
  double get secondsPerPage => measures / pages * beatsPerMeasure * 60 / bpm;

  /// How long before a flip the arrow shows: a measure or 2 seconds, whichever
  /// is longer, but never more than 40% of the page.
  double get warningSeconds =>
      math.min(math.max(beatsPerMeasure * 60 / bpm, 2.0), secondsPerPage * 0.4);
}

/// Pieces uploaded while the app is open. Saving them to an account comes
/// later (plan.md, Accounts).
final sheetLibrary = ValueNotifier<List<SheetPiece>>(const []);

abstract class SheetDocument {
  int get pageCount;

  Widget page(int index);

  Future<void> dispose();
}

Future<SheetDocument> Function(Uint8List bytes) openSheet = PdfSheet.open;

Future<({String name, Uint8List bytes})?> Function() pickSheet = pickPdf;
