import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/presentation/theme/app_theme.dart';
import '../../../../core/presentation/widgets/chart_key.dart';
import '../../../../core/presentation/widgets/chart_marker.dart';
import '../../../../core/presentation/widgets/data_table_tile.dart';
import '../../domain/models/calm_record.dart';
import '../../domain/models/wind_day.dart';

/// How many calm days each year had, and would have with today's wind farms.
class YearsChart extends StatelessWidget {
  const YearsChart({required this.record, super.key});

  final CalmRecord record;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final axisStyle = TextStyle(fontSize: 12, color: colors.mutedInk);
    final all = [
      for (final year in record.years)
        (
          then: record.year(year, Fleet.then),
          today: record.year(year, Fleet.today),
        ),
    ];
    // A year that has just begun would look like a very windy one.
    final years = [
      for (final year in all)
        if (year.then.isComparable) year,
    ];
    final first = years.first.then.year;
    Color color(Fleet fleet) => switch (fleet) {
      Fleet.then => colors.quietMark,
      Fleet.today => colors.blue,
    };
    List<FlSpot> spots(Fleet fleet) => [
      for (final (:then, :today) in years)
        FlSpot(
          (then.year - first).toDouble(),
          (fleet == Fleet.then ? then : today).calmDays.length.toDouble(),
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          _summary(years.map((year) => year.today)),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 24,
          runSpacing: 8,
          children: [
            for (final fleet in Fleet.values)
              ChartKey.line(
                label: fleet.label,
                color: color(fleet),
                strong: fleet == Fleet.today,
              ),
          ],
        ),
        const SizedBox(height: 20),
        Semantics(
          label: 'Line chart of the calm days in each year.',
          child: SizedBox(
            height: 260,
            child: LayoutBuilder(
              builder: (context, constraints) {
                // Room for the four digits of a year.
                final step = (years.length * 44 / constraints.maxWidth).ceil();
                return LineChart(
                  LineChartData(
                    minX: 0,
                    maxX: (years.length - 1).toDouble(),
                    minY: 0,
                    maxY: 400,
                    borderData: FlBorderData(show: false),
                    gridData: FlGridData(
                      drawVerticalLine: false,
                      horizontalInterval: 100,
                      getDrawingHorizontalLine: (value) => FlLine(
                        color: value == 0 ? colors.quietMark : colors.line,
                        strokeWidth: 1,
                      ),
                    ),
                    titlesData: FlTitlesData(
                      topTitles: const AxisTitles(),
                      rightTitles: const AxisTitles(),
                      leftTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 36,
                          interval: 100,
                          getTitlesWidget: (value, meta) => SideTitleWidget(
                            meta: meta,
                            child: Text('${value.round()}', style: axisStyle),
                          ),
                        ),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 28,
                          interval: step.toDouble(),
                          // The chart also asks for a label on the last year.
                          getTitlesWidget: (value, meta) => value % step != 0
                              ? const SizedBox.shrink()
                              : SideTitleWidget(
                                  meta: meta,
                                  child: Text(
                                    '${first + value.round()}',
                                    style: axisStyle,
                                  ),
                                ),
                        ),
                      ),
                    ),
                    lineTouchData: LineTouchData(
                      getTouchedSpotIndicator: chartMarker(colors),
                      touchTooltipData: LineTouchTooltipData(
                        fitInsideHorizontally: true,
                        fitInsideVertically: true,
                        maxContentWidth: 220,
                        getTooltipColor: (_) => colors.ink,
                        getTooltipItems: (spots) => [
                          for (final (index, spot) in spots.indexed)
                            LineTooltipItem(
                              '${index == 0 ? '${first + spot.x.round()}\n' : ''}'
                              '${spot.y.round()}  '
                              '${Fleet.values[spot.barIndex].label}',
                              TextStyle(
                                color: colors.surface,
                                fontWeight:
                                    Fleet.values[spot.barIndex] == Fleet.today
                                    ? FontWeight.w700
                                    : FontWeight.w400,
                              ),
                            ),
                        ],
                      ),
                    ),
                    lineBarsData: [
                      for (final fleet in Fleet.values)
                        LineChartBarData(
                          spots: spots(fleet),
                          color: color(fleet),
                          barWidth: fleet == Fleet.today ? 3 : 2,
                          dotData: const FlDotData(show: false),
                        ),
                    ],
                  ),
                  duration: Duration.zero,
                );
              },
            ),
          ),
        ),
        DataTableTile(
          columns: const [
            'Year',
            'Calm days',
            'Calm and dark',
            'With today’s wind farms',
          ],
          rows: [
            for (final (:then, :today) in all)
              [
                '${then.year}${then.isOver ? '' : ', so far'}',
                '${then.calmDays.length}',
                '${then.dark}',
                '${today.calmDays.length}',
              ],
          ],
        ),
      ],
    );
  }

  static String _summary(Iterable<CalmYear> years) {
    final ordered = years.toList()
      ..sort((a, b) => a.calmDays.length.compareTo(b.calmDays.length));
    final (fewest, most) = (ordered.first, ordered.last);
    return 'Given each year’s weather, today’s wind farms would have had '
        '${fewest.calmDays.length} to ${most.calmDays.length} calm days. So '
        'the fall since 2009 comes from new wind farms, not from windier '
        'weather. Weather like that of ${most.year} would still bring '
        '${most.calmDays.length}.';
  }
}
