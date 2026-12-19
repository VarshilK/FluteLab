import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flute_ai/main.dart';
import 'package:flute_ai/widgets/metronome_sheet.dart';
import 'package:flute_ai/widgets/practice_sheet.dart';
import 'package:flute_ai/widgets/tuner_sheet.dart';
import 'package:flute_ai/widgets/vibrato_sheet.dart';

Future<void> pumpApp(WidgetTester tester) {
  // Tall enough that every tool card is built.
  tester.view.physicalSize = const Size(800, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  return tester.pumpWidget(const FluteAIApp(themeMode: ThemeMode.dark));
}

Future<void> pumpSheet(WidgetTester tester, Widget sheet) =>
    tester.pumpWidget(MaterialApp(home: Scaffold(body: sheet)));

void main() {
  testWidgets('opens on Home and reaches all three pages', (tester) async {
    await pumpApp(tester);
    expect(find.text('Your intelligent practice companion.'), findsOneWidget);

    await tester.tap(find.text('AI Training'));
    await tester.pumpAndSettle();
    expect(find.text('Scales Practice'), findsOneWidget);
    expect(find.text('Angle Check'), findsOneWidget);
    expect(find.text('Ask Your Coach'), findsOneWidget);
    expect(find.text('Coming soon'), findsNWidgets(3));

    await tester.tap(find.text('About'));
    await tester.pumpAndSettle();
    expect(find.text('About Us'), findsOneWidget);
  });

  testWidgets('unfinished Home tools do not open', (tester) async {
    await pumpApp(tester);
    expect(find.text('Coming soon'), findsNWidgets(3));
    for (final tool in ['Tuner', 'Vibrato Scanner', 'Fingering Chart']) {
      await tester.ensureVisible(find.text(tool));
      await tester.tap(find.text(tool));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.close_rounded), findsNothing, reason: tool);
    }
  });

  testWidgets('metronome opens', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Metronome'));
    await tester.pumpAndSettle();
    expect(find.byType(MetronomeSheet), findsOneWidget);
  });

  testWidgets('tuner never invents a note', (tester) async {
    await pumpSheet(tester, const TunerSheet());
    await tester.ensureVisible(find.text('Listen'));
    await tester.tap(find.text('Listen'));
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('No note detected'), findsOneWidget);
    expect(find.text('-- Hz'), findsOneWidget);
  });

  testWidgets('vibrato scanner never invents a reading', (tester) async {
    await pumpSheet(tester, const VibratoSheet());
    await tester.ensureVisible(find.text('Scan'));
    await tester.tap(find.text('Scan'));
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('No vibrato detected'), findsOneWidget);
    expect(find.text('--'), findsNWidgets(2));
  });

  testWidgets('scale practice never invents a score', (tester) async {
    await pumpSheet(tester, const PracticeSheet());
    await tester.ensureVisible(find.text('Start Practice'));
    await tester.tap(find.text('Start Practice'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 20));
    await tester.pumpAndSettle();
    // Each label appears once in the legend and again only in a score.
    expect(find.text('Correct'), findsOneWidget);
    expect(find.text('Wrong'), findsOneWidget);
  });
}
