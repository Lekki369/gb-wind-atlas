import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/domain/uk_time.dart';
import '../../../../core/presentation/theme/app_theme.dart';
import '../../../../core/presentation/utils/format_number.dart';
import '../../../../core/presentation/utils/format_time.dart';
import '../../../../core/presentation/widgets/chart_key.dart';
import '../../../../core/presentation/widgets/chart_marker.dart';
import '../../../../core/presentation/widgets/data_table_tile.dart';
import '../../../overview/domain/models/generation_snapshot.dart';
import '../../../replay/presentation/providers/replay_notifier.dart';
import '../../domain/models/market_day.dart';
import '../providers/market_providers.dart';

/// Price above wind for one day, on the same time axis. Tapping either one
/// moves the replay to that half hour.
class DayChart extends ConsumerWidget {
  const DayChart({required this.day, super.key});

  final MarketDay day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final date = formatDay(toUkTime(day.start));
    // Every day shares one scale, so that days can be compared.
    final week = [
      for (final day in ref.watch(marketDaysProvider)) ...day.halfHours,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          label:
              'Charts of price and wind for each half hour of $date. The '
              'table below has the same numbers.',
          excludeSemantics: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 24,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  const Text('Price, £ per MWh'),
                  if (day.belowZero.isNotEmpty)
                    ChartKey.area(
                      label: 'Price below zero',
                      color: _belowZeroColor(colors),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              _HalfHourChart(
                day: day,
                height: 200,
                color: colors.aqua,
                value: (halfHour) => halfHour.price,
                week: week,
                axisLabel: (value) =>
                    '${value < 0 ? '−' : ''}£${value.abs().round()}',
              ),
              const SizedBox(height: 16),
              const Text('Wind, GW'),
              const SizedBox(height: 8),
              _HalfHourChart(
                day: day,
                height: 150,
                color: colors.blue,
                value: (halfHour) => switch (halfHour.wind) {
                  null => null,
                  final wind => wind / 1000,
                },
                week: week,
                axisLabel: (value) => '${value.round()}',
                showTimes: true,
              ),
            ],
          ),
        ),
        DataTableTile(
          columns: const ['Time', 'Price, £ per MWh', 'Wind, GW'],
          rows: [
            for (final halfHour in day.halfHours)
              [
                '${formatUkClock(halfHour.start)} to '
                    '${formatUkClock(halfHour.end)}',
                switch (halfHour.price) {
                  null => 'Not reported',
                  final price => formatPounds(price),
                },
                switch (halfHour.wind) {
                  null => 'Not reported',
                  final wind => formatGigawatts(wind),
                },
              ],
          ],
        ),
      ],
    );
  }
}

Color _belowZeroColor(AppColors colors) =>
    colors.quietMark.withValues(alpha: 0.28);

class _HalfHourChart extends ConsumerWidget {
  const _HalfHourChart({
    required this.day,
    required this.height,
    required this.color,
    required this.value,
    required this.week,
    required this.axisLabel,
    this.showTimes = false,
  });

  final MarketDay day;
  final double height;
  final Color color;
  final double? Function(GenerationSnapshot halfHour) value;
  final List<GenerationSnapshot> week;
  final String Function(double value) axisLabel;
  final bool showTimes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final axisStyle = TextStyle(fontSize: 12, color: colors.mutedInk);
    final axis = _axis(week.map(value).nonNulls);
    final byPosition = {
      for (final halfHour in day.halfHours)
        day.position(halfHour.start): halfHour,
    };
    final selected = ref.watch(selectedSnapshotProvider);
    final playhead = selected != null && day.contains(selected.start)
        ? day.position(selected.start) + 0.5
        : null;

    return SizedBox(
      height: height + (showTimes ? 28 : 0),
      child: LineChart(
        LineChartData(
          minX: 0,
          maxX: day.length.toDouble(),
          minY: axis.min,
          maxY: axis.max,
          borderData: FlBorderData(show: false),
          gridData: FlGridData(
            drawVerticalLine: false,
            horizontalInterval: axis.interval,
            getDrawingHorizontalLine: (value) => FlLine(
              color: value == 0 ? colors.quietMark : colors.line,
              strokeWidth: 1,
            ),
          ),
          rangeAnnotations: RangeAnnotations(
            verticalRangeAnnotations: [
              for (final run in day.belowZero)
                VerticalRangeAnnotation(
                  x1: day.position(run.start).toDouble(),
                  x2: day.position(run.end).toDouble(),
                  color: _belowZeroColor(colors),
                ),
            ],
          ),
          extraLinesData: ExtraLinesData(
            verticalLines: [
              if (playhead != null)
                VerticalLine(x: playhead, color: colors.ink, strokeWidth: 1.5),
            ],
          ),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 44,
                interval: axis.interval,
                minIncluded: axis.min % axis.interval == 0,
                getTitlesWidget: (value, meta) => SideTitleWidget(
                  meta: meta,
                  child: Text(axisLabel(value), style: axisStyle),
                ),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: showTimes,
                reservedSize: 28,
                interval: 1,
                getTitlesWidget: (value, meta) {
                  final time = day.start.add(
                    Duration(minutes: 30 * value.round()),
                  );
                  final clock = toUkTime(time);
                  if (clock.hour % 6 != 0 || clock.minute != 0) {
                    return const SizedBox.shrink();
                  }
                  return SideTitleWidget(
                    meta: meta,
                    fitInside: SideTitleFitInsideData.fromTitleMeta(
                      meta,
                      distanceFromEdge: 0,
                    ),
                    child: Text(formatUkClock(time), style: axisStyle),
                  );
                },
              ),
            ),
          ),
          lineTouchData: LineTouchData(
            touchSpotThreshold: 20,
            getTouchedSpotIndicator: chartMarker(colors),
            mouseCursorResolver: (_, response) =>
                response?.lineBarSpots?.isNotEmpty ?? false
                ? SystemMouseCursors.click
                : SystemMouseCursors.basic,
            touchCallback: (event, response) {
              final spot = response?.lineBarSpots?.firstOrNull;
              final halfHour = byPosition[spot?.x.floor()];
              if (event is FlTapUpEvent && halfHour != null) {
                ref.read(replayProvider.notifier).select(halfHour.start);
              }
            },
            touchTooltipData: LineTouchTooltipData(
              fitInsideHorizontally: true,
              fitInsideVertically: true,
              getTooltipColor: (_) => colors.ink,
              getTooltipItems: (spots) => [
                for (final spot in spots)
                  switch (byPosition[spot.x.floor()]) {
                    null => null,
                    final halfHour => LineTooltipItem(
                      _describe(halfHour),
                      TextStyle(color: colors.surface),
                    ),
                  },
              ],
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: _steps(),
              isStepLineChart: true,
              color: color,
              barWidth: 2,
              belowBarData: BarAreaData(
                show: true,
                applyCutOffY: true,
                color: color.withValues(alpha: 0.16),
              ),
              aboveBarData: BarAreaData(
                show: axis.min < 0,
                applyCutOffY: true,
                color: color.withValues(alpha: 0.16),
              ),
              dotData: FlDotData(
                checkToShowDot: (spot, _) => spot.x == playhead,
                getDotPainter: (_, _, _, _) => FlDotCirclePainter(
                  radius: 4,
                  color: color,
                  strokeWidth: 2,
                  strokeColor: colors.surface,
                ),
              ),
            ),
          ],
        ),
        duration: Duration.zero,
      ),
    );
  }

  /// A flat step for each half hour, with a gap where one is missing.
  ///
  /// The points are in the middle of the steps, so a touch finds the half hour
  /// under it. Two more points extend each run to its outer edges.
  List<FlSpot> _steps() {
    const edge = 0.001;
    final spots = <FlSpot>[];
    int? before;
    for (final halfHour in day.halfHours) {
      final y = value(halfHour);
      if (y == null) continue;
      final x = day.position(halfHour.start);
      if (before == null || x > before + 1) {
        if (before != null) {
          spots
            ..add(FlSpot(before + 1 - edge, spots.last.y))
            ..add(FlSpot.nullSpot);
        }
        spots.add(FlSpot(x + edge, y));
      }
      spots.add(FlSpot(x + 0.5, y));
      before = x;
    }
    if (before != null) spots.add(FlSpot(before + 1 - edge, spots.last.y));
    return spots;
  }

  static String _describe(GenerationSnapshot halfHour) {
    final price = halfHour.price;
    final wind = halfHour.wind;
    return [
      '${formatUkClock(halfHour.start)} to ${formatUkClock(halfHour.end)}',
      price == null ? 'No price' : '${formatPounds(price)} per MWh',
      wind == null ? 'Wind not reported' : '${formatGigawatts(wind)} GW wind',
    ].join('\n');
  }

  /// Round limits that include zero, with at most five steps. A small dip below
  /// zero gets a little room, not a whole step.
  static ({double min, double max, double interval}) _axis(
    Iterable<double> values,
  ) {
    final lowest = values.fold(0.0, math.min);
    final highest = values.fold(0.0, math.max);
    final interval = const [
      1.0,
      2.0,
      5.0,
      10.0,
      20.0,
      50.0,
      100.0,
      200.0,
    ].firstWhere((step) => (highest - lowest) / step <= 5, orElse: () => 1000);
    final room = interval / 5;
    return (
      min: (lowest / room).floor() * room,
      max: math.max(1, (highest / interval).ceil()) * interval,
      interval: interval,
    );
  }
}
