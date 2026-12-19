import 'package:flutter/material.dart';
import '../widgets/tool_card.dart';

/// Entry point for the AI features. Each card stays "Coming soon" until it
/// uses real measurements (see plan.md, section 9).
class AITrainingPage extends StatelessWidget {
  const AITrainingPage({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF0E0E1A) : const Color(0xFFF4F1EE);
    final textColor = isDark ? Colors.white : const Color(0xFF1C1C3A);
    final subColor = isDark ? Colors.white54 : Colors.black45;

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: ListView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(24, 40, 24, 30),
          children: [
            Text(
              'AI Training',
              style: TextStyle(
                color: textColor,
                fontSize: 36,
                fontWeight: FontWeight.w800,
                letterSpacing: -1.0,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Practice with feedback.',
              style: TextStyle(color: subColor, fontSize: 15),
            ),
            const SizedBox(height: 36),
            const ToolCard(
              icon: Icons.piano_rounded,
              title: 'Scales Practice',
              subtitle: 'Pitch and timing for every note',
              gradientColors: [Color(0xFF11998E), Color(0xFF38EF7D)],
              comingSoon: true,
            ),
            const SizedBox(height: 14),
            const ToolCard(
              icon: Icons.videocam_outlined,
              title: 'Angle Check',
              subtitle: 'Posture and flute angle',
              gradientColors: [Color(0xFFFF6B6B), Color(0xFFFF8E53)],
              comingSoon: true,
            ),
            const SizedBox(height: 14),
            const ToolCard(
              icon: Icons.auto_awesome,
              title: 'Ask Your Coach',
              subtitle: 'Ask any flute question',
              gradientColors: [Color(0xFF5B8CFF), Color(0xFF8B5CF6)],
              comingSoon: true,
            ),
          ],
        ),
      ),
    );
  }
}
