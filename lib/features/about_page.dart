import 'package:flutter/material.dart';

import '../app/metronome_settings.dart';
import '../app/settings.dart';
import '../app/widgets.dart';

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        text,
        style: theme.textTheme.titleMedium!.copyWith(
          fontWeight: FontWeight.w600,
        ),
      ),
    );
    return SectionPage(
      title: 'About',
      children: [
        heading('Team'),
        const Card(
          child: Column(
            children: [
              _Person('Varshil Kaipu', 'VK', 'Founder'),
              Divider(height: 1),
              _Person('Ryan Dennis', 'RD', 'Cofounder'),
            ],
          ),
        ),
        const SizedBox(height: 28),
        heading('Settings'),
        Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ValueListenableBuilder(
                valueListenable: settings.theme,
                builder: (context, mode, _) => _Setting(
                  'Appearance',
                  SegmentedButton(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: ThemeMode.light,
                        label: Text('Light'),
                      ),
                      ButtonSegment(value: ThemeMode.dark, label: Text('Dark')),
                    ],
                    selected: {mode},
                    onSelectionChanged: (s) => settings.theme.value = s.first,
                  ),
                ),
              ),
              const Divider(height: 1),
              const _Setting('Note names', AccidentalToggle()),
              const Divider(height: 1),
              ValueListenableBuilder(
                valueListenable: settings.a4,
                builder: (context, a4, _) => _Setting(
                  'Tuning reference',
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Lower tuning reference',
                        onPressed: a4 > Settings.minA4
                            ? () => settings.a4.value--
                            : null,
                        icon: const Icon(Icons.remove),
                      ),
                      Text('A = $a4 Hz'),
                      IconButton(
                        tooltip: 'Raise tuning reference',
                        onPressed: a4 < Settings.maxA4
                            ? () => settings.a4.value++
                            : null,
                        icon: const Icon(Icons.add),
                      ),
                    ],
                  ),
                ),
              ),
              const Divider(height: 1),
              const _Setting('Metronome sound', ClickSoundPicker()),
              const Divider(height: 1),
              const _Setting(
                'Metronome changes color on each click (EPILEPSY WARNING)',
                BeatColorsSwitch(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 28),
        Text(
          'FluteLab 1.0.0',
          textAlign: TextAlign.center,
          style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _Person extends StatelessWidget {
  const _Person(this.name, this.initials, this.role);

  final String name, initials, role;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      leading: ExcludeSemantics(
        child: CircleAvatar(
          backgroundColor: colors.primaryContainer,
          foregroundColor: colors.onPrimaryContainer,
          child: Text(initials),
        ),
      ),
      title: Text(name),
      subtitle: Text(role),
    );
  }
}

class _Setting extends StatelessWidget {
  const _Setting(this.label, this.control);

  final String label;
  final Widget control;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 16,
      runSpacing: 10,
      children: [
        Text(label, style: Theme.of(context).textTheme.bodyLarge),
        control,
      ],
    ),
  );
}
