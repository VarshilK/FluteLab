import 'package:flutter/material.dart';

import '../app/widgets.dart';
import 'fingering_page.dart';
import 'metronome_page.dart';
import 'tuner_page.dart';
import 'vibrato_page.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) => const SectionPage(
    title: 'FluteLab',
    children: [
      ToolGrid([
        Tool('Metronome', Icons.timer_outlined, MetronomePage.new),
        Tool('Tuner', Icons.tune, TunerPage.new),
        Tool('Vibrato Scanner', Icons.graphic_eq, VibratoPage.new),
        Tool('Fingering Chart', Icons.piano, FingeringPage.new),
      ]),
    ],
  );
}
