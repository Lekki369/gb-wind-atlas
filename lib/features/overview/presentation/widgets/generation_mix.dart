import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/presentation/theme/app_theme.dart';
import '../../../../core/presentation/utils/format_number.dart';
import '../../domain/models/fuel.dart';
import '../../domain/models/generation_snapshot.dart';

/// Generation by type, largest first, with wind highlighted.
class GenerationMix extends StatelessWidget {
  const GenerationMix({required this.snapshot, super.key});

  final GenerationSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final outputs = [
      for (final fuel in Fuel.values)
        (fuel: fuel, megawatts: snapshot.outputOf(fuel)),
    ];
    final active = outputs.where((o) => o.megawatts != 0).toList()
      ..sort((a, b) => (b.megawatts ?? -1).compareTo(a.megawatts ?? -1));
    final idle = [
      for (final output in outputs)
        if (output.megawatts == 0) output.fuel.label.toLowerCase(),
    ];
    final largest = [
      1,
      for (final output in active) output.megawatts ?? 0,
    ].reduce(math.max);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        for (final (:fuel, :megawatts) in active)
          MergeSemantics(
            child: Row(
              children: [
                SizedBox(width: 120, child: Text(fuel.label)),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: math.max(0, megawatts ?? 0) / largest,
                      child: Container(
                        height: 14,
                        decoration: BoxDecoration(
                          color: fuel == Fuel.wind
                              ? colors.blue
                              : colors.quietMark,
                          borderRadius: const BorderRadius.horizontal(
                            right: Radius.circular(4),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: megawatts == null ? 96 : 56,
                  child: Text(
                    megawatts == null
                        ? 'Not reported'
                        : formatGigawatts(megawatts),
                    textAlign: TextAlign.end,
                    style: TextStyle(
                      fontWeight: fuel == Fuel.wind
                          ? FontWeight.w700
                          : FontWeight.w400,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (idle.isNotEmpty)
          Text(
            'Not generating: ${idle.join(', ')}',
            style: TextStyle(color: colors.mutedInk),
          ),
      ],
    );
  }
}
