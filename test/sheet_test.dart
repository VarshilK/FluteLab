import 'dart:typed_data';

import 'package:flutelab/app/settings.dart';
import 'package:flutelab/main.dart';
import 'package:flutelab/sheet/sheet_music.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeSheet implements SheetDocument {
  FakeSheet(this.pageCount);

  @override
  final int pageCount;
  bool disposed = false;

  @override
  Widget page(int index) => Text('Sheet page ${index + 1}');

  @override
  Future<void> dispose() async => disposed = true;
}

SheetPiece piece({bool repeats = false, int measures = 40, int pages = 4}) =>
    SheetPiece(
      title: 'Sonata',
      bytes: Uint8List(1),
      pages: pages,
      repeats: repeats,
      measures: measures,
      bpm: 120,
    );

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    settings.theme.value = ThemeMode.dark;
    sheetLibrary.value = const [];
    openSheet = (_) async => FakeSheet(4);
    pickSheet = () async => (name: 'Sonata.pdf', bytes: Uint8List(1));
  });

  test('page time follows tempo and measures', () {
    final p = piece();
    expect(p.secondsPerPage, 20);
    expect(p.warningSeconds, 2);
    p.bpm = 60;
    expect(p.secondsPerPage, 40);
    expect(p.warningSeconds, 4);
    expect(piece(measures: 4).warningSeconds, closeTo(0.8, 1e-9));
    expect(piece(repeats: true).canAutoFlip, isFalse);
  });

  Future<void> openMusic(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const FluteLabApp());
    await tester.tap(find.text('Advanced Tools'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sheet Music'));
    await tester.pumpAndSettle();
  }

  testWidgets('uploading asks about repeats and opens the music', (
    tester,
  ) async {
    await openMusic(tester);
    await tester.tap(find.text('Upload PDF'));
    await tester.pumpAndSettle();
    expect(find.text('About this piece'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Sonata'), findsOneWidget);
    Finder save() => find.widgetWithText(FilledButton, 'Save');
    expect(tester.widget<FilledButton>(save()).onPressed, isNull);

    expect(
      find.text('Does it have repeats, D.S., D.C. or a coda?'),
      findsNothing,
    );
    await tester.tap(find.text('Yes'));
    await tester.pump();
    expect(tester.widget<FilledButton>(save()).onPressed, isNull);
    await tester.tap(find.text('No').last);
    await tester.pump();
    expect(tester.widget<FilledButton>(save()).onPressed, isNull);
    await tester.tap(find.text('3'));
    await tester.enterText(find.byType(TextField).last, '48');
    await tester.pump();
    await tester.tap(save());
    await tester.pumpAndSettle();

    expect(find.text('Sheet page 1'), findsOneWidget);
    expect(find.text('1 / 4'), findsOneWidget);
    final p = sheetLibrary.value.single;
    expect((p.repeats, p.beatsPerMeasure, p.measures), (false, 3, 48));

    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Sonata'), findsOneWidget);
    expect(find.text('4 pages'), findsOneWidget);
  });

  testWidgets('pages flip by hand, by key and by themselves', (tester) async {
    final p = piece();
    sheetLibrary.value = [p];
    await openMusic(tester);
    await tester.tap(find.text('Sonata'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Next page'));
    await tester.pump();
    expect(find.text('2 / 4'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(find.text('1 / 4'), findsOneWidget);
    await tester.tapAt(const Offset(370, 420));
    await tester.pump();
    expect(find.text('Sheet page 2'), findsOneWidget);
    await tester.tapAt(const Offset(20, 420));
    await tester.pump();
    expect(find.text('Sheet page 1'), findsOneWidget);

    await tester.tap(find.text('Play'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 17));
    expect(find.byIcon(Icons.arrow_forward), findsNothing);
    await tester.pump(const Duration(milliseconds: 1500));
    expect(find.byIcon(Icons.arrow_forward), findsOneWidget);
    expect(find.text('Sheet page 1'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1600));
    expect(find.text('Sheet page 2'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_forward), findsNothing);
    expect(find.text('2 / 4'), findsNothing, reason: 'controls hide');

    await tester.tapAt(const Offset(195, 420));
    await tester.pump();
    await tester.tap(find.text('Pause'));
    await tester.pump(const Duration(seconds: 60));
    expect(find.text('2 / 4'), findsOneWidget);

    await tester.tap(find.byType(Switch));
    await tester.pump();
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(p.lastPage, 1);
  });

  testWidgets('a piece with repeats is only flipped by hand', (tester) async {
    sheetLibrary.value = [piece(repeats: true, measures: 0)];
    await openMusic(tester);
    await tester.tap(find.text('Sonata'));
    await tester.pumpAndSettle();
    expect(find.text('Play'), findsNothing);
    expect(find.byType(Switch), findsNothing);
    await tester.pump(const Duration(minutes: 2));
    expect(find.text('1 / 4'), findsOneWidget);
    await tester.tap(find.byTooltip('Next page'));
    await tester.pump();
    expect(find.text('2 / 4'), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
  });

  testWidgets('no auto flip skips the other questions', (tester) async {
    await openMusic(tester);
    await tester.tap(find.text('Upload PDF'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('No'));
    await tester.pump();
    expect(
      find.text('Does it have repeats, D.S., D.C. or a coda?'),
      findsNothing,
    );
    expect(find.text('Measures in the piece'), findsNothing);
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    expect(sheetLibrary.value.single.canAutoFlip, isFalse);
    expect(find.text('Play'), findsNothing);
    expect(find.byType(Switch), findsNothing);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
  });

  testWidgets('repeats mean no auto flip yet', (tester) async {
    await openMusic(tester);
    await tester.tap(find.text('Upload PDF'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yes'));
    await tester.pump();
    await tester.tap(find.text('Yes').last);
    await tester.pump();
    expect(find.text('No auto-flip available (yet)'), findsOneWidget);
    expect(find.text('Measures in the piece'), findsNothing);
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    expect(sheetLibrary.value.single.canAutoFlip, isFalse);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
  });

  testWidgets('a file that is not a PDF shows a message', (tester) async {
    openSheet = (_) async => throw const FormatException();
    await openMusic(tester);
    await tester.tap(find.text('Upload PDF'));
    await tester.pumpAndSettle();
    expect(find.text('This file could not be opened.'), findsOneWidget);
    expect(sheetLibrary.value, isEmpty);
  });
}
