import 'package:flutter/material.dart';

import '../features/about_page.dart';
import '../features/advanced_tools_page.dart';
import '../features/home_page.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  static const _tabs = [
    (
      'Advanced Tools',
      Icons.insights_outlined,
      Icons.insights,
      AdvancedToolsPage(),
    ),
    ('Home', Icons.home_outlined, Icons.home, HomePage()),
    ('About', Icons.info_outline, Icons.info, AboutPage()),
  ];
  int _index = 1;

  void _select(int i) => setState(() => _index = i);

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 800;
    final colors = Theme.of(context).colorScheme;
    final pages = IndexedStack(
      key: const ValueKey('pages'),
      index: _index,
      children: [for (final t in _tabs) t.$4],
    );
    return Scaffold(
      body: SafeArea(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (wide) ...[
              NavigationRail(
                selectedIndex: _index,
                onDestinationSelected: _select,
                labelType: NavigationRailLabelType.all,
                minWidth: 96,
                destinations: [
                  for (final t in _tabs)
                    NavigationRailDestination(
                      icon: Icon(t.$2),
                      selectedIcon: Icon(t.$3),
                      label: Text(t.$1),
                    ),
                ],
              ),
              VerticalDivider(width: 1, color: colors.outlineVariant),
            ],
            Expanded(child: pages),
          ],
        ),
      ),
      bottomNavigationBar: wide
          ? null
          : DecoratedBox(
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: colors.outlineVariant)),
              ),
              child: NavigationBar(
                selectedIndex: _index,
                onDestinationSelected: _select,
                destinations: [
                  for (final t in _tabs)
                    NavigationDestination(
                      icon: Icon(t.$2),
                      selectedIcon: Icon(t.$3),
                      label: t.$1,
                    ),
                ],
              ),
            ),
    );
  }
}
