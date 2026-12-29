import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/presentation/theme/app_theme.dart';
import '../../../../core/presentation/utils/format_number.dart';
import '../../../../core/presentation/widgets/chart_key.dart';
import '../../../../core/presentation/widgets/chart_marker.dart';
import '../../../../core/presentation/widgets/data_table_tile.dart';
import '../../domain/models/climate_report.dart';

/// Compares this El Niño with three earlier strong ones, month by month.
class StrengthChart extends HookWidget {
  const StrengthChart({required this.report, super.key});

  static const _length = 17;
  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  /// Dash patterns tell the grey lines apart.
  static const _dashes = [
    [2, 4],
    [8, 5],
    null,
  ];

  final ClimateReport report;

  @override
  Widget build(BuildContext context) {
    final index = useState(OceanIndex.relative);
    final colors = AppColors.of(context);
    final axisStyle = TextStyle(fontSize: 12, color: colors.mutedInk);
    final events = report.events[index.value]!.entries.toList();

    String name(int year) =>
        '$year/${((year + 1) % 100).toString().padLeft(2, '0')}';
    bool current(int year) => year == report.currentEvent;
    Color color(int year) => current(year) ? colors.blue : colors.quietMark;
    List<int>? dashes(int i) => current(events[i].key) ? null : _dashes[i];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 24,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SegmentedButton<OceanIndex>(
              showSelectedIcon: false,
              segments: [
                for (final value in OceanIndex.values)
                  ButtonSegment(value: value, label: Text(value.label)),
              ],
              selected: {index.value},
              onSelectionChanged: (value) => index.value = value.single,
            ),
            for (final (i, MapEntry(key: year)) in events.indexed)
              ChartKey.line(
                label: name(year),
                color: color(year),
                dashes: dashes(i),
                strong: current(year),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Text(switch (index.value) {
          OceanIndex.relative =>
            'The relative index removes the warming of the tropics as a whole, '
                'so events decades apart compare fairly.',
          OceanIndex.traditional =>
            'The traditional index includes long-term ocean warming, which '
                'makes recent events look stronger.',
        }, style: TextStyle(color: colors.mutedInk)),
        const SizedBox(height: 20),
        Semantics(
          label:
              'Line chart. ${name(report.currentEvent)} has reached '
              '${events.last.value.last.toStringAsFixed(1)} degrees above '
              'normal on the ${index.value.label.toLowerCase()} index.',
          child: SizedBox(
            height: 280,
            child: LineChart(
              LineChartData(
                minX: 0,
                maxX: _length - 1,
                minY: -1,
                maxY: 3,
                borderData: FlBorderData(show: false),
                gridData: FlGridData(
                  drawVerticalLine: false,
                  horizontalInterval: 1,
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
                      interval: 1,
                      getTitlesWidget: (value, meta) => SideTitleWidget(
                        meta: meta,
                        child: Text(
                          '${formatSigned(value, decimals: 0)} °C',
                          style: axisStyle,
                        ),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    axisNameWidget: Text(
                      'Middle month, from the year each event began',
                      style: axisStyle,
                    ),
                    axisNameSize: 24,
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 28,
                      maxIncluded: false,
                      interval: 3,
                      getTitlesWidget: (value, meta) => SideTitleWidget(
                        meta: meta,
                        child: Text(
                          _months[value.round() % 12],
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
                    getTooltipColor: (_) => colors.ink,
                    getTooltipItems: (spots) => [
                      for (final spot in spots)
                        LineTooltipItem(
                          '${name(events[spot.barIndex].key)}  '
                          '${formatSigned(spot.y, decimals: 2)} °C',
                          TextStyle(
                            color: colors.surface,
                            fontWeight: current(events[spot.barIndex].key)
                                ? FontWeight.w700
                                : FontWeight.w400,
                          ),
                        ),
                    ],
                  ),
                ),
                lineBarsData: [
                  for (final (i, MapEntry(key: year, value: values))
                      in events.indexed)
                    LineChartBarData(
                      spots: [
                        for (final (x, y) in values.indexed)
                          FlSpot(x.toDouble(), y),
                      ],
                      color: color(year),
                      barWidth: current(year) ? 3 : 2,
                      dashArray: dashes(i),
                      dotData: FlDotData(
                        show: current(year),
                        checkToShowDot: (spot, _) =>
                            spot.x == values.length - 1,
                      ),
                    ),
                ],
              ),
              duration: Duration.zero,
            ),
          ),
        ),
        DataTableTile(
          columns: [
            'Middle month',
            for (final event in events) name(event.key),
          ],
          rows: [
            for (var i = 0; i < _length; i++)
              [
                '${_months[i % 12]}${i < 12 ? '' : ', next year'}',
                for (final event in events)
                  i < event.value.length
                      ? formatSigned(event.value[i], decimals: 2)
                      : 'Not yet',
              ],
          ],
        ),
      ],
    );
  }
}
