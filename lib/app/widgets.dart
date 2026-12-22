import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'settings.dart';

class SectionPage extends StatelessWidget {
  const SectionPage({super.key, required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) =>
      _Centred(maxWidth: 760, children: [PageTitle(title), ...children]);
}

class PageTitle extends StatelessWidget {
  const PageTitle(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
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
  );
}

class ToolPage extends StatelessWidget {
  const ToolPage({
    super.key,
    required this.title,
    required this.children,
    this.namesNotes = false,
    this.fill = false,
    this.maxWidth,
    this.footer,
  });

  final String title;

  final bool namesNotes;

  final bool fill;
  final double? maxWidth;

  /// Stays at the bottom of the window while [children] scroll.
  final Widget? footer;
  final List<Widget> children;

  double get _width => maxWidth ?? (fill ? 760 : 1080);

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
    body: SafeArea(
      child: _Centred(maxWidth: _width, fill: fill, children: children),
    ),
    bottomNavigationBar: footer == null
        ? null
        : SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: Center(
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: math.min(1080, _width)),
                  child: footer,
                ),
              ),
            ),
          ),
  );
}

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
  const _Centred({
    required this.maxWidth,
    required this.children,
    this.fill = false,
  });

  final double maxWidth;
  final bool fill;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    const padding = EdgeInsets.fromLTRB(20, 8, 20, 24);
    final column = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        padding: padding,
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: maxWidth,
              minHeight: fill
                  ? (box.maxHeight - padding.vertical).clamp(0, double.infinity)
                  : 0,
            ),
            child: fill ? IntrinsicHeight(child: column) : column,
          ),
        ),
      ),
    );
  }
}

class Tool {
  const Tool(this.name, this.icon, this.page);

  final String name;
  final IconData icon;

  final Widget Function()? page;
}

class ToolTile extends StatelessWidget {
  const ToolTile(this.tool, {super.key, this.large = false});

  final Tool tool;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final open = tool.page;
    final ready = open != null;
    final icon = Icon(
      tool.icon,
      size: large ? 44 : 28,
      color: ready ? colors.primary : colors.onSurfaceVariant,
    );
    return Card(
      child: InkWell(
        onTap: ready
            ? () => Navigator.of(
                context,
              ).push(MaterialPageRoute<void>(builder: (_) => open()))
            : null,
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                if (large)
                  Container(
                    width: 88,
                    height: 88,
                    decoration: BoxDecoration(
                      color: colors.primaryContainer,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: icon,
                  )
                else
                  icon,
                SizedBox(height: large ? 16 : 8),
                Text(
                  tool.name,
                  textAlign: TextAlign.center,
                  style:
                      (large
                              ? theme.textTheme.titleLarge
                              : theme.textTheme.titleSmall)!
                          .copyWith(
                            fontWeight: FontWeight.w600,
                            fontSize: large ? 18 : null,
                            color: ready
                                ? colors.onSurface
                                : colors.onSurfaceVariant,
                          ),
                ),
                if (!ready)
                  Text(
                    'Coming soon',
                    style: TextStyle(color: colors.onSurfaceVariant),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class TwoPane extends StatelessWidget {
  const TwoPane({super.key, required this.left, required this.right});

  final Widget left, right;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => box.maxWidth < 820
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [left, const SizedBox(height: 16), right],
          )
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 2, child: left),
              const SizedBox(width: 20),
              Expanded(flex: 3, child: right),
            ],
          ),
  );
}

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(padding: const EdgeInsets.all(20), child: child),
  );
}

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
