import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/settings.dart';
import '../app/widgets.dart';
import 'fingering_page.dart';
import 'metronome_page.dart';
import 'tuner_page.dart';
import 'vibrato_page.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  static const _tools = [
    Tool('Metronome', Icons.timer_outlined, MetronomePage.new),
    Tool('Tuner', Icons.tune, TunerPage.new),
    Tool('Vibrato Scanner', Icons.graphic_eq, VibratoPage.new),
    Tool('Fingering Chart', Icons.piano, FingeringPage.new),
  ];

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final gap = box.maxWidth >= 600 ? 16.0 : 12.0;
      Widget row(int first) => Expanded(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: ToolTile(_tools[first], large: true)),
            SizedBox(width: gap),
            Expanded(child: ToolTile(_tools[first + 1], large: true)),
          ],
        ),
      );
      return SingleChildScrollView(
        child: Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 1180),
            height: math.max(box.maxHeight, 420),
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ValueListenableBuilder(
                  valueListenable: settings.instrument,
                  builder: (context, _, _) => PageTitle(settings.studioName),
                ),
                row(0),
                SizedBox(height: gap),
                row(2),
              ],
            ),
          ),
        ),
      );
    },
  );
}
