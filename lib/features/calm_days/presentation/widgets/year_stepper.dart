import 'package:material_ui/material_ui.dart';

/// Steps through the years, or jumps to one from a list.
class YearStepper extends StatelessWidget {
  const YearStepper({
    required this.years,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final List<int> years;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      IconButton(
        tooltip: 'Previous year',
        onPressed: selected > years.first
            ? () => onSelected(selected - 1)
            : null,
        icon: const Icon(Icons.chevron_left),
      ),
      PopupMenuButton<int>(
        tooltip: 'Choose a year',
        initialValue: selected,
        onSelected: onSelected,
        itemBuilder: (_) => [
          for (final year in years.reversed)
            PopupMenuItem(value: year, child: Text('$year')),
        ],
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          child: Row(
            children: [
              Text('$selected', style: Theme.of(context).textTheme.titleLarge),
              const Icon(Icons.arrow_drop_down),
            ],
          ),
        ),
      ),
      IconButton(
        tooltip: 'Next year',
        onPressed: selected < years.last
            ? () => onSelected(selected + 1)
            : null,
        icon: const Icon(Icons.chevron_right),
      ),
    ],
  );
}
