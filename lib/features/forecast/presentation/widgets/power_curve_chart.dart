import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/presentation/theme/app_theme.dart';
import '../../../../core/presentation/widgets/chart_key.dart';
import '../../../../core/presentation/widgets/chart_marker.dart';
import '../../../../core/presentation/widgets/data_table_tile.dart';
import '../../domain/models/wind_model.dart';

/// The curves that the model learned, each as a share of its own highest value.
class PowerCurveChart extends StatelessWidget {
  const PowerCurveChart({required this.model, super.key});

  static const _landDashes = [6, 4];

  final WindModel model;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final axisStyle = TextStyle(fontSize: 12, color: colors.mutedInk);
    final curves = [
      (name: 'At sea', dashes: null, percent: _percent(model.newest.sea)),
      (
        name: 'On land',
        dashes: _landDashes,
        percent: _percent(model.newest.land),
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 24,
          runSpacing: 8,
          children: [
            for (final curve in curves)
              ChartKey.line(
                label: curve.name,
                color: colors.blue,
                dashes: curve.dashes,
              ),
          ],
        ),
        const SizedBox(height: 16),
        Semantics(
          label:
              'Chart of power against wind speed, for wind farms at sea and on '
              'land. The table below has the same numbers.',
          excludeSemantics: true,
          child: SizedBox(
            height: 200,
            child: LineChart(
              LineChartData(
                minX: 0,
                maxX: model.speeds.last,
                minY: 0,
                maxY: 100,
                borderData: FlBorderData(show: false),
                gridData: FlGridData(
                  drawVerticalLine: false,
                  horizontalInterval: 50,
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
                      reservedSize: 44,
                      interval: 50,
                      getTitlesWidget: (value, meta) => SideTitleWidget(
                        meta: meta,
                        child: Text('${value.round()}%', style: axisStyle),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    axisNameWidget: Text(
                      'Wind speed 100 m up, in m/s',
                      style: axisStyle,
                    ),
                    axisNameSize: 24,
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 28,
                      interval: 5,
                      getTitlesWidget: (value, meta) => SideTitleWidget(
                        meta: meta,
                        child: Text('${value.round()}', style: axisStyle),
                      ),
                    ),
                  ),
                ),
                lineTouchData: LineTouchData(
                  touchSpotThreshold: 20,
                  getTouchedSpotIndicator: chartMarker(colors),
                  touchTooltipData: LineTouchTooltipData(
                    maxContentWidth: 200,
                    fitInsideHorizontally: true,
                    fitInsideVertically: true,
                    getTooltipColor: (_) => colors.ink,
                    getTooltipItems: (spots) => [
                      for (final spot in spots)
                        LineTooltipItem(
                          '${curves[spot.barIndex].name}  ${spot.y.round()}% '
                          'at ${spot.x.round()} m/s',
                          TextStyle(color: colors.surface),
                        ),
                    ],
                  ),
                ),
                lineBarsData: [
                  for (final curve in curves)
                    LineChartBarData(
                      spots: [
                        for (final (index, percent) in curve.percent.indexed)
                          FlSpot(model.speeds[index], percent),
                      ],
                      color: colors.blue,
                      barWidth: 2,
                      dashArray: curve.dashes,
                      dotData: const FlDotData(show: false),
                    ),
                ],
              ),
              duration: Duration.zero,
            ),
          ),
        ),
        DataTableTile(
          columns: [
            'Wind speed, m/s',
            for (final curve in curves) '${curve.name}, %',
          ],
          rows: [
            for (final (index, speed) in model.speeds.indexed)
              [
                '${speed.round()}',
                for (final curve in curves) '${curve.percent[index].round()}',
              ],
          ],
        ),
      ],
    );
  }

  static List<double> _percent(List<double> curve) {
    final highest = curve.reduce(math.max);
    return [for (final value in curve) 100 * value / highest];
  }
}
