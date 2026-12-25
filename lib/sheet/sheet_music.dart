import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/widgets.dart';

import '../account/account.dart';
import 'pdf_sheet.dart';

class SheetPiece {
  SheetPiece({
    required this.title,
    this.bytes,
    this.id,
    this.storagePath,
    required this.pages,
    this.autoFlip = true,
    required this.repeats,
    this.beatsPerMeasure = 4,
    this.measures = 0,
    this.bpm = 80,
  });

  final String title;

  /// The PDF. Pieces from the account load it when first opened.
  Uint8List? bytes;

  /// Set once the piece is saved to the account.
  final String? id;
  final String? storagePath;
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

  bool get inAccount => id != null;

  Future<Uint8List> load() async =>
      bytes ??= await accounts.downloadPiece(this);

  SheetPiece saved({required String id, required String storagePath}) =>
      SheetPiece(
        title: title,
        bytes: bytes,
        id: id,
        storagePath: storagePath,
        pages: pages,
        autoFlip: autoFlip,
        repeats: repeats,
        beatsPerMeasure: beatsPerMeasure,
        measures: measures,
        bpm: bpm,
      )..lastPage = lastPage;

  bool get canAutoFlip => autoFlip && !repeats && measures > 0;

  /// How long each page lasts, taking the measures as spread evenly.
  double get secondsPerPage => measures / pages * beatsPerMeasure * 60 / bpm;

  /// How long before a flip the arrow shows: a measure or 2 seconds, whichever
  /// is longer, but never more than 40% of the page.
  double get warningSeconds =>
      math.min(math.max(beatsPerMeasure * 60 / bpm, 2.0), secondsPerPage * 0.4);
}

/// The student's pieces: from the account when signed in, otherwise only those
/// uploaded since the app was opened.
final sheetLibrary = ValueNotifier<List<SheetPiece>>(const []);

abstract class SheetDocument {
  int get pageCount;

  Widget page(int index);

  Future<void> dispose();
}

Future<SheetDocument> Function(Uint8List bytes) openSheet = PdfSheet.open;

Future<({String name, Uint8List bytes})?> Function() pickSheet = pickPdf;
