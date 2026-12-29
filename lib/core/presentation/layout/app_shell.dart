import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// The main sections, with tabs on top when wide and below when narrow.
class AppShell extends StatelessWidget {
  const AppShell({required this.shell, super.key});

  static const _destinations = [
    (label: 'Wind now', icon: Icons.air),
    (label: 'Forecast', icon: Icons.show_chart),
    (label: 'Prices', icon: Icons.currency_pound),
    (label: 'El Niño', icon: Icons.public),
    (label: 'About', icon: Icons.info_outline),
  ];

  final StatefulNavigationShell shell;

  void _open(int index) =>
      shell.goBranch(index, initialLocation: index == shell.currentIndex);

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final wide = MediaQuery.sizeOf(context).width >= 800;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        shape: Border(bottom: BorderSide(color: colors.line)),
        title: const Text(
          'GB Wind Atlas',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        actions: [
          if (wide)
            for (final (index, item) in _destinations.indexed)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: _Tab(
                  label: item.label,
                  icon: item.icon,
                  selected: index == shell.currentIndex,
                  onPressed: () => _open(index),
                ),
              ),
          const SizedBox(width: 8),
        ],
      ),
      body: shell,
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: shell.currentIndex,
              onDestinationSelected: _open,
              destinations: [
                for (final item in _destinations)
                  NavigationDestination(
                    icon: Icon(item.icon),
                    label: item.label,
                  ),
              ],
            ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Semantics(
      selected: selected,
      child: TextButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 18),
        label: Text(label),
        style: TextButton.styleFrom(
          foregroundColor: selected ? colors.ink : colors.mutedInk,
          backgroundColor: selected ? colors.line : null,
        ),
      ),
    );
  }
}
