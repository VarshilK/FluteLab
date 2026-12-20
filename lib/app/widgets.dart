import 'package:flutter/material.dart';

import 'settings.dart';

/// A main page: a title and centred content.
class SectionPage extends StatelessWidget {
  const SectionPage({super.key, required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => _Centred(
    maxWidth: 760,
    children: [
      Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 20),
        child: Semantics(
          header: true,
          child: Text(
            title,
            style: Theme.of(
              context,
            ).textTheme.headlineMedium!.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
      ),
      ...children,
    ],
  );
}

/// A tool opened from a card.
class ToolPage extends StatelessWidget {
  const ToolPage({
    super.key,
    required this.title,
    required this.children,
    this.namesNotes = false,
  });

  final String title;

  /// Shows the switch between sharps and flats.
  final bool namesNotes;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(title),
      actions: [
        if (namesNotes)
          const Padding(
            padding: EdgeInsets.only(right: 12),
            child: AccidentalToggle(),
          ),
      ],
    ),
    body: SafeArea(child: _Centred(maxWidth: 640, children: children)),
  );
}

/// Chooses between A♯ and B♭ for notes that have two names.
class AccidentalToggle extends StatelessWidget {
  const AccidentalToggle({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: settings.flats,
    builder: (context, flats, _) => SegmentedButton(
      showSelectedIcon: false,
      segments: const [
        ButtonSegment(value: false, label: Text('A♯'), tooltip: 'Use sharps'),
        ButtonSegment(value: true, label: Text('B♭'), tooltip: 'Use flats'),
      ],
      selected: {flats},
      onSelectionChanged: (s) => settings.flats.value = s.first,
    ),
  );
}

class _Centred extends StatelessWidget {
  const _Centred({required this.maxWidth, required this.children});

  final double maxWidth;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
    child: Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    ),
  );
}

class Tool {
  const Tool(this.name, this.icon, this.page);

  final String name;
  final IconData icon;

  /// Null when the tool is not ready.
  final Widget Function()? page;
}

/// One column on phones, two on wide screens.
class ToolGrid extends StatelessWidget {
  const ToolGrid(this.tools, {super.key});

  final List<Tool> tools;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      const gap = 12.0;
      final columns = box.maxWidth >= 560 ? 2 : 1;
      final width = (box.maxWidth - gap * (columns - 1)) / columns;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final t in tools) SizedBox(width: width, child: _ToolCard(t)),
        ],
      );
    },
  );
}

class _ToolCard extends StatelessWidget {
  const _ToolCard(this.tool);

  final Tool tool;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final open = tool.page;
    final ready = open != null;
    return Card(
      child: InkWell(
        onTap: ready
            ? () => Navigator.of(
                context,
              ).push(MaterialPageRoute<void>(builder: (_) => open()))
            : null,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Icon(
                tool.icon,
                size: 28,
                color: ready ? colors.primary : colors.onSurfaceVariant,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  tool.name,
                  style: theme.textTheme.titleMedium!.copyWith(
                    fontWeight: FontWeight.w600,
                    color: ready ? colors.onSurface : colors.onSurfaceVariant,
                  ),
                ),
              ),
              if (ready)
                Icon(Icons.chevron_right, color: colors.onSurfaceVariant)
              else
                Text(
                  'Coming soon',
                  style: theme.textTheme.bodyMedium!.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A padded card.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(padding: const EdgeInsets.all(20), child: child),
  );
}

/// A measurement with its name.
class Stat extends StatelessWidget {
  const Stat(this.label, this.value, {super.key});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MergeSemantics(
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: theme.textTheme.titleLarge!.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium!.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// The main start and stop button of a tool.
class StartButton extends StatelessWidget {
  const StartButton({
    super.key,
    required this.running,
    required this.onPressed,
    this.start = 'Start',
  });

  final bool running;
  final VoidCallback? onPressed;
  final String start;

  @override
  Widget build(BuildContext context) => FilledButton.icon(
    onPressed: onPressed,
    icon: Icon(running ? Icons.stop : Icons.play_arrow),
    label: Text(running ? 'Stop' : start),
  );
}

class ErrorNote extends StatelessWidget {
  const ErrorNote(this.message, {super.key});

  final String? message;

  @override
  Widget build(BuildContext context) => message == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Text(
            message!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        );
}
