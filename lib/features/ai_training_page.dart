import 'package:flutter/material.dart';

import '../app/widgets.dart';
import '../vision/pose_camera.dart';
import 'angle_page.dart';
import 'scales_page.dart';

class AITrainingPage extends StatelessWidget {
  const AITrainingPage({super.key});

  @override
  Widget build(BuildContext context) => const SectionPage(
    title: 'AI Training',
    children: [
      ToolGrid([
        Tool('Scales Practice', Icons.music_note_outlined, ScalesPage.new),
        Tool(
          'Angle Check',
          Icons.accessibility_new,
          poseSupported ? AnglePage.new : null,
        ),
        Tool('Ask Your Coach', Icons.chat_bubble_outline, null),
      ]),
    ],
  );
}
