import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/widgets.dart';
import '../coach/coach_panel.dart';
import '../vision/pose_camera.dart';
import 'angle_page.dart';
import 'scales_page.dart';

/// The practice tools with the coach filling the rest of the screen.
class AITrainingPage extends StatefulWidget {
  const AITrainingPage({super.key});

  @override
  State<AITrainingPage> createState() => _AITrainingPageState();
}

class _AITrainingPageState extends State<AITrainingPage> {
  static const _tools = [
    Tool('Scales Practice', Icons.music_note_outlined, ScalesPage.new),
    Tool(
      'Angle Check',
      Icons.accessibility_new,
      poseSupported ? AnglePage.new : null,
    ),
  ];

  /// Keeps the conversation when the layout changes.
  final _coachKey = GlobalKey();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final wide = box.maxWidth >= 820;
      // The phone keyboard needs the room more than the tools do.
      final typing = !wide && View.of(context).viewInsets.bottom > 0;
      final coach = CoachPanel(key: _coachKey);
      return SingleChildScrollView(
        child: Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 1180),
            height: math.max(box.maxHeight, typing ? 260 : 600),
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!typing) const PageTitle('AI Training'),
                if (!typing && !wide) ...[
                  SizedBox(
                    height: 112,
                    child: Row(
                      children: [
                        Expanded(child: ToolTile(_tools[0])),
                        const SizedBox(width: 12),
                        Expanded(child: ToolTile(_tools[1])),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (wide) ...[
                        SizedBox(
                          width: 280,
                          child: Column(
                            children: [
                              Expanded(child: ToolTile(_tools[0], large: true)),
                              const SizedBox(height: 16),
                              Expanded(child: ToolTile(_tools[1], large: true)),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                      ],
                      Expanded(child: coach),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
