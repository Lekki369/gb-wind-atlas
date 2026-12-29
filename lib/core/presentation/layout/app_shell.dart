import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// The main sections, with tabs on top when wide and below when narrow.
///
/// A narrow screen has room for five tabs, so About is a button at the top there.
class AppShell extends HookWidget {
  const AppShell({required this.shell, super.key});

  static const _sections = [
    (label: 'Wind now', icon: Icons.air),
    (label: 'Forecast', icon: Icons.show_chart),
    (label: 'Prices', icon: Icons.currency_pound),
    (label: 'Calm days', icon: Icons.calendar_month),
    (label: 'El Niño', icon: Icons.public),
  ];
  static const _about = (label: 'About', icon: Icons.info_outline);

  final StatefulNavigationShell shell;

  void _open(int index) =>
      shell.goBranch(index, initialLocation: index == shell.currentIndex);

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 800;
    final withIcons = width >= 920;
    final inAbout = shell.currentIndex == _sections.length;
    // Where the arrow on the About page leads.
    final section = useRef(0);
    if (!inAbout) section.value = shell.currentIndex;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        shape: Border(bottom: BorderSide(color: colors.line)),
        centerTitle: false,
        leading: inAbout && !wide
            ? BackButton(onPressed: () => _open(section.value))
            : null,
        title: const Text(
          'GB Wind Atlas',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        actions: [
          if (wide)
            for (final (index, item) in [..._sections, _about].indexed)
              Padding(
                padding: EdgeInsets.only(right: withIcons ? 8 : 4),
                child: _Tab(
                  label: item.label,
                  icon: withIcons ? item.icon : null,
                  selected: index == shell.currentIndex,
                  onPressed: () => _open(index),
                ),
              )
          else if (!inAbout)
            IconButton(
              tooltip: _about.label,
              onPressed: () => _open(_sections.length),
              icon: Icon(_about.icon),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: shell,
      bottomNavigationBar: wide || inAbout
          ? null
          : NavigationBar(
              selectedIndex: shell.currentIndex,
              onDestinationSelected: _open,
              destinations: [
                for (final item in _sections)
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

  /// Null where only the names fit.
  final IconData? icon;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Semantics(
      selected: selected,
      child: TextButton.icon(
        onPressed: onPressed,
        icon: icon == null ? null : Icon(icon, size: 18),
        label: Text(label),
        style: TextButton.styleFrom(
          foregroundColor: selected ? colors.ink : colors.mutedInk,
          backgroundColor: selected ? colors.line : null,
        ),
      ),
    );
  }
}
