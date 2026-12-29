import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/presentation/theme/app_theme.dart';
import '../../../../core/presentation/utils/format_number.dart';
import '../../../../core/presentation/widgets/data_table_tile.dart';
import '../../domain/models/uk_wind_study.dart';

/// One dot per month or winter, with a bar at the average of each row.
class WindComparisonChart extends StatelessWidget {
  const WindComparisonChart({required this.study, super.key});

  static const _limit = 45.0;

  final UkWindStudy study;

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(color: AppColors.of(context).mutedInk);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'British wind speed compared with normal, ${study.period}. Each dot '
          'is one month or winter, and the bar is the average.',
          style: muted,
        ),
        const SizedBox(height: 16),
        for (final row in study.comparisons)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text.rich(
                  TextSpan(
                    text: row.label,
                    children: [
                      TextSpan(
                        text: '  ${row.cases.length} ${row.unit}',
                        style: muted,
                      ),
                    ],
                  ),
                ),
                Row(
                  spacing: 12,
                  children: [
                    Expanded(
                      child: _Strip(row: row, limit: _limit),
                    ),
                    SizedBox(
                      width: 48,
                      child: Text(
                        '${formatSigned(row.mean, decimals: 0)}%',
                        textAlign: TextAlign.end,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        Row(
          spacing: 12,
          children: [
            Expanded(
              child: Row(
                children: [
                  Expanded(child: Text('Calmer', style: muted)),
                  Text('Normal', style: muted),
                  Expanded(
                    child: Text(
                      'Windier',
                      textAlign: TextAlign.end,
                      style: muted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 48),
          ],
        ),
        DataTableTile(
          columns: const ['Case', 'Count', 'Average', 'Lowest', 'Highest'],
          rows: [
            for (final row in study.comparisons)
              [
                row.label,
                '${row.cases.length} ${row.unit}',
                _percent(row.mean),
                _percent(row.cases.map((c) => c.percent).reduce(math.min)),
                _percent(row.cases.map((c) => c.percent).reduce(math.max)),
              ],
          ],
        ),
      ],
    );
  }
}

String _percent(double value) => '${formatSigned(value)}%';

class _Strip extends StatelessWidget {
  const _Strip({required this.row, required this.limit});

  static const _height = 32.0;
  static const _dot = 10.0;

  final WindComparison row;
  final double limit;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final crowded = row.cases.length > 10;
    return SizedBox(
      height: _height,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          double x(double percent) =>
              (percent.clamp(-limit, limit) + limit) / (2 * limit) * width;
          return Stack(
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: _height / 2,
                child: Container(height: 1, color: colors.line),
              ),
              Positioned(
                left: width / 2,
                top: 0,
                bottom: 0,
                child: Container(width: 1, color: colors.quietMark),
              ),
              for (final item in row.cases)
                Positioned(
                  left: x(item.percent) - _dot / 2,
                  top: (_height - _dot) / 2,
                  child: Tooltip(
                    message: '${item.label}: ${_percent(item.percent)}',
                    child: Container(
                      width: _dot,
                      height: _dot,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: colors.quietMark.withValues(
                          alpha: crowded ? 0.35 : 0.8,
                        ),
                      ),
                    ),
                  ),
                ),
              Positioned(
                left: x(row.mean) - 2,
                top: 2,
                bottom: 2,
                child: IgnorePointer(
                  child: Container(
                    width: 4,
                    decoration: BoxDecoration(
                      color: colors.blue,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
