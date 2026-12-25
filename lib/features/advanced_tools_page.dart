import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/widgets.dart';
import '../coach/coach_panel.dart';
import '../vision/pose_camera.dart';
import 'angle_page.dart';
import 'scales_page.dart';
import 'sheet_music_page.dart';

class AdvancedToolsPage extends StatefulWidget {
  const AdvancedToolsPage({super.key});

  @override
  State<AdvancedToolsPage> createState() => _AdvancedToolsPageState();
}

class _AdvancedToolsPageState extends State<AdvancedToolsPage> {
  static const _tools = [
    Tool('Scales Practice', Icons.music_note_outlined, ScalesPage.new),
    Tool('Sheet Music', Icons.library_music_outlined, SheetMusicPage.new),
    Tool(
      'Angle Check',
      Icons.accessibility_new,
      poseSupported ? AnglePage.new : null,
    ),
  ];

  final _coachKey = GlobalKey();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final wide = box.maxWidth >= 820;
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
                if (!typing) const PageTitle('Advanced Tools'),
                if (!typing && !wide) ...[
                  SizedBox(
                    height: 112,
                    child: Row(
                      children: [
                        for (final (i, t) in _tools.indexed) ...[
                          if (i > 0) const SizedBox(width: 12),
                          Expanded(child: ToolTile(t)),
                        ],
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
                              for (final (i, t) in _tools.indexed) ...[
                                if (i > 0) const SizedBox(height: 16),
                                Expanded(child: ToolTile(t, large: true)),
                              ],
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
