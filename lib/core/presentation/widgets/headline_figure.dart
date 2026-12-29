import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// The main number on a page, with what it measures and what it means.
class HeadlineFigure extends StatelessWidget {
  const HeadlineFigure({
    required this.label,
    required this.value,
    required this.unit,
    required this.meaning,
    super.key,
  });

  final String label;

  /// Null when it was not reported.
  final String? value;
  final String unit;
  final String meaning;

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(color: AppColors.of(context).mutedInk);
    final value = this.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: muted),
        Text.rich(
          TextSpan(
            text: value ?? 'Not reported',
            children: [
              if (value != null)
                TextSpan(
                  text: ' $unit',
                  style: muted.copyWith(fontSize: 22, letterSpacing: -0.3),
                ),
            ],
          ),
          style: TextStyle(
            fontSize: value == null ? 28 : 56,
            height: 1.15,
            fontWeight: FontWeight.w700,
            letterSpacing: -1.5,
          ),
        ),
        Text(meaning, style: Theme.of(context).textTheme.titleMedium),
      ],
    );
  }
}
