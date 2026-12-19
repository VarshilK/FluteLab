import 'package:flutter/material.dart';
import '../widgets/tool_card.dart';
import '../widgets/metronome_sheet.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  void _openSheet(BuildContext context, Widget sheet) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.6),
      builder: (_) => sheet,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF0E0E1A) : const Color(0xFFF4F1EE);
    final textColor = isDark ? Colors.white : const Color(0xFF1C1C3A);
    final subColor = isDark ? Colors.white54 : Colors.black45;

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 40),
              Text(
                'Flute AI',
                style: TextStyle(
                  color: textColor,
                  fontSize: 36,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1.0,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Your intelligent practice companion.',
                style: TextStyle(color: subColor, fontSize: 15),
              ),
              const SizedBox(height: 40),

              Text(
                'TOOLS',
                style: TextStyle(
                  color: subColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.8,
                ),
              ),
              const SizedBox(height: 16),

              Expanded(
                child: ListView(
                  physics: const BouncingScrollPhysics(),
                  children: [
                    ToolCard(
                      icon: Icons.timer_outlined,
                      title: 'Metronome',
                      subtitle: '50 – 500 BPM • Advanced mode',
                      gradientColors: const [
                        Color(0xFF5B8CFF),
                        Color(0xFF8B5CF6)
                      ],
                      onTap: () => _openSheet(context, const MetronomeSheet()),
                    ),
                    const SizedBox(height: 14),
                    ToolCard(
                      icon: Icons.tune_rounded,
                      title: 'Tuner',
                      subtitle: '440 Hz reference • Cent display',
                      gradientColors: const [
                        Color(0xFFFF6B6B),
                        Color(0xFFFF8E53)
                      ],
                      comingSoon: true,
                    ),
                    const SizedBox(height: 14),
                    ToolCard(
                      icon: Icons.graphic_eq_rounded,
                      title: 'Vibrato Scanner',
                      subtitle: 'Waveform • Frequency analysis',
                      gradientColors: const [
                        Color(0xFF11998E),
                        Color(0xFF38EF7D)
                      ],
                      comingSoon: true,
                    ),
                    const SizedBox(height: 14),
                    ToolCard(
                      icon: Icons.piano_outlined,
                      title: 'Fingering Chart',
                      subtitle: 'All notes C4–C7 • Key diagrams',
                      gradientColors: const [
                        Color(0xFF5B8CFF),
                        Color(0xFF8B5CF6)
                      ],
                      // Hidden until the fingering data is corrected (plan.md, C4).
                      comingSoon: true,
                    ),
                    const SizedBox(height: 30),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}