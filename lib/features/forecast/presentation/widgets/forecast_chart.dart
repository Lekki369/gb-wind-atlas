import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/domain/uk_time.dart';
import '../../../../core/presentation/theme/app_theme.dart';
import '../../../../core/presentation/utils/format_number.dart';
import '../../../../core/presentation/utils/format_time.dart';
import '../../../../core/presentation/widgets/chart_key.dart';
import '../../../../core/presentation/widgets/chart_marker.dart';
import '../../../../core/presentation/widgets/data_table_tile.dart';
import '../../domain/models/wind_forecast.dart';

/// Both forecasts as lines over what the wind did, hour by hour.
class ForecastChart extends StatelessWidget {
  const ForecastChart({
    required this.forecast,
    required this.delayed,
    super.key,
  });

  final WindForecast forecast;

  /// Whether the newest reading is too old to call "now".
  final bool delayed;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final turnedDown = colors.blue.withValues(alpha: 0.18);
    final generated = colors.blue.withValues(alpha: 0.42);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 24,
          runSpacing: 8,
          children: [
            ChartKey.area(
              label: 'Generated',
              // The two areas overlap, so their colours add up.
              color: Color.alphaBlend(generated, turnedDown),
            ),
            ChartKey.area(label: 'Turned down', color: turnedDown),
            ChartKey.line(label: 'Official forecast', color: colors.ink),
            ChartKey.line(label: 'Our forecast', color: colors.magenta),
          ],
        ),
        const SizedBox(height: 16),
        Semantics(
          label:
              'Chart of wind power and both forecasts for each hour. The table '
              'below has the average for each day.',
          excludeSemantics: true,
          child: LayoutBuilder(
            builder: (context, constraints) => SizedBox(
              height: constraints.maxWidth < 560 ? 260 : 340,
              child: _Plot(
                forecast: forecast,
                delayed: delayed,
                width: constraints.maxWidth,
                generated: generated,
                turnedDown: turnedDown,
              ),
            ),
          ),
        ),
        DataTableTile(
          columns: const [
            'Daily average',
            'Generated, GW',
            'Turned down, GW',
            'Official forecast, GW',
            'Our forecast, GW',
          ],
          rows: _dailyAverages(),
        ),
      ],
    );
  }

  /// A day that has begun covers only the hours whose readings are complete.
  List<List<String>> _dailyAverages() {
    final days = <DateTime, List<ForecastHour>>{};
    for (final hour in forecast.hours) {
      (days[ukMidnight(toUkTime(hour.time))] ??= []).add(hour);
    }
    return [
      for (final MapEntry(key: midnight, value: hours) in days.entries)
        if (toUkTime(midnight) case final date)
          _averages(
            '${formatWeekday(date)} ${formatDay(date)}'
            '${midnight == _today ? ', so far' : ''}',
            [
              hours.where((hour) => hour.possible != null),
              hours.where((hour) => hour.generated != null),
              hours,
            ].firstWhere((known) => known.isNotEmpty),
          ),
    ];
  }

  DateTime get _today => ukMidnight(toUkTime(forecast.through));

  static List<String> _averages(String day, Iterable<ForecastHour> hours) => [
    day,
    for (final values in [
      [for (final hour in hours) hour.generated],
      [for (final hour in hours) hour.turnedDown],
      [for (final hour in hours) hour.official],
      [for (final hour in hours) hour.ours],
    ])
      if (values.nonNulls.toList() case final known
          when known.length == values.length)
        formatGigawatts(known.reduce((a, b) => a + b) / known.length)
      else
        '–',
  ];
}

String _describeTime(DateTime time) {
  final date = toUkTime(time);
  return '${formatWeekday(date)} ${formatDay(date)}, ${formatUkClock(time)}';
}

class _Plot extends StatelessWidget {
  const _Plot({
    required this.forecast,
    required this.delayed,
    required this.width,
    required this.generated,
    required this.turnedDown,
  });

  static const _axisWidth = 32.0;

  final WindForecast forecast;
  final bool delayed;
  final double width;
  final Color generated;
  final Color turnedDown;

  double _x(DateTime time) => time.difference(forecast.start).inMinutes / 60;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final axisStyle = TextStyle(fontSize: 12, color: colors.mutedInk);
    final hours = forecast.hours;
    final highest = [
      for (final hour in hours) ...[
        ?hour.generated,
        ?hour.possible,
        ?hour.official,
        ?hour.ours,
      ],
    ].fold(1000.0, math.max);
    final interval = const [
      1.0,
      2.0,
      5.0,
    ].firstWhere((step) => highest / 1000 / step <= 5, orElse: () => 10);

    LineChartBarData line(
      double? Function(ForecastHour hour) value, {
      required Color color,
      double width = 2,
      Color? fill,
    }) => LineChartBarData(
      spots: [
        for (final hour in hours)
          switch (value(hour)) {
            null => FlSpot.nullSpot,
            final megawatts => FlSpot(_x(hour.time), megawatts / 1000),
          },
      ],
      color: color,
      barWidth: width,
      dotData: const FlDotData(show: false),
      belowBarData: BarAreaData(show: fill != null, color: fill),
    );

    return LineChart(
      LineChartData(
        minX: 0,
        maxX: _x(forecast.finish),
        minY: 0,
        maxY: (highest / 1000 / interval).ceil() * interval,
        borderData: FlBorderData(show: false),
        gridData: FlGridData(
          drawVerticalLine: false,
          horizontalInterval: interval,
          getDrawingHorizontalLine: (value) => FlLine(
            color: value == 0 ? colors.quietMark : colors.line,
            strokeWidth: 1,
          ),
        ),
        extraLinesData: ExtraLinesData(
          extraLinesOnTop: false,
          verticalLines: [
            for (
              var midnight = _nextMidnight(forecast.start);
              midnight.isBefore(forecast.finish);
              midnight = _nextMidnight(midnight)
            )
              VerticalLine(x: _x(midnight), color: colors.line, strokeWidth: 1),
            VerticalLine(
              x: _x(forecast.through),
              color: colors.quietMark,
              strokeWidth: 1.5,
              label: VerticalLineLabel(
                show: true,
                alignment: Alignment.topRight,
                labelResolver: (_) =>
                    delayed ? formatUkClock(forecast.through) : 'Now',
                style: axisStyle.copyWith(color: colors.ink),
              ),
            ),
          ],
        ),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: _axisWidth,
              interval: interval,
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
              // Every other step is near the middle of a day.
              interval: 12,
              getTitlesWidget: (value, meta) {
                final time = toUkTime(
                  forecast.start.add(Duration(minutes: (value * 60).round())),
                );
                if ((time.hour - 12).abs() > 1) return const SizedBox.shrink();
                final wide = meta.parentAxisSize > 620;
                return SideTitleWidget(
                  meta: meta,
                  child: Text(
                    wide
                        ? '${formatWeekday(time)} ${time.day}'
                        : formatWeekday(time),
                    style: axisStyle,
                  ),
                );
              },
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          // Less than an hour, so that every line answers for the same one.
          touchSpotThreshold: 0.75 * (width - _axisWidth) / _x(forecast.finish),
          getTouchedSpotIndicator: chartMarker(colors),
          touchTooltipData: LineTouchTooltipData(
            maxContentWidth: 200,
            fitInsideHorizontally: true,
            fitInsideVertically: true,
            getTooltipColor: (_) => colors.ink,
            // One box for the hour, whichever lines have a value there.
            getTooltipItems: (spots) => [
              for (final (index, spot) in spots.indexed)
                index > 0
                    ? null
                    : LineTooltipItem(
                        _describe(spot.x),
                        TextStyle(color: colors.surface),
                        textAlign: TextAlign.left,
                      ),
            ],
          ),
        ),
        lineBarsData: [
          line(
            (hour) => hour.possible,
            color: colors.blue,
            width: 1.5,
            fill: turnedDown,
          ),
          line(
            (hour) => hour.generated,
            color: colors.blue,
            width: 1,
            fill: generated,
          ),
          line((hour) => hour.official, color: colors.ink),
          line((hour) => hour.ours, color: colors.magenta),
        ],
      ),
      duration: Duration.zero,
    );
  }

  static DateTime _nextMidnight(DateTime time) =>
      ukMidnight(toUkTime(time).add(const Duration(days: 1)));

  String _describe(double x) {
    final hour = forecast.hours.firstWhere((hour) => _x(hour.time) >= x);
    return [
      _describeTime(hour.time),
      for (final (name, value) in [
        ('Generated', hour.generated),
        ('Turned down', hour.turnedDown),
        ('Official forecast', hour.official),
        ('Our forecast', hour.ours),
      ])
        if (value != null) '$name ${formatGigawatts(value)} GW',
    ].join('\n');
  }
}
