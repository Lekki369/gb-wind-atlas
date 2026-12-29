import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// A smaller number under its name, with an optional explanation.
class LabeledFigure extends StatelessWidget {
  const LabeledFigure({
    required this.label,
    required this.value,
    this.note,
    super.key,
  });

  final String label;
  final String value;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final muted = text.bodyMedium?.copyWith(
      color: AppColors.of(context).mutedInk,
    );
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: muted),
          Text(value, style: text.titleLarge),
          if (note case final note?) Text(note, style: muted),
        ],
      ),
    );
  }
}
