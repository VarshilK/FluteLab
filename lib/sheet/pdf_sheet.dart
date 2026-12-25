import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/widgets.dart';
import 'package:pdfrx/pdfrx.dart';

import 'sheet_music.dart';

class PdfSheet implements SheetDocument {
  PdfSheet._(this._document);

  final PdfDocument _document;

  static Future<SheetDocument> open(Uint8List bytes) async {
    await pdfrxFlutterInitialize();
    return PdfSheet._(await PdfDocument.openData(bytes));
  }

  @override
  int get pageCount => _document.pages.length;

  @override
  Widget page(int index) => PdfPageView(
    key: ValueKey(index),
    document: _document,
    pageNumber: index + 1,
  );

  @override
  Future<void> dispose() => _document.dispose();
}

Future<({String name, Uint8List bytes})?> pickPdf() async {
  final file = await FilePicker.pickFile(
    type: FileType.custom,
    allowedExtensions: const ['pdf'],
  );
  if (file == null) return null;
  return (name: file.name, bytes: await file.xFile.readAsBytes());
}
