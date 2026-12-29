import 'package:material_ui/material_ui.dart';

import '../../../../core/domain/uk_time.dart';
import '../../../../core/presentation/theme/app_theme.dart';
import '../../../../core/presentation/utils/format_number.dart';
import '../../../../core/presentation/utils/format_time.dart';
import '../../../../core/presentation/widgets/chart_key.dart';
import '../../../overview/presentation/widgets/reading_time.dart';
import '../../domain/models/wind_forecast.dart';

/// Average wind on the day after the newest reading, in both forecasts.
class TomorrowHeadline extends StatelessWidget {
  const TomorrowHeadline({
    required this.forecast,
    required this.now,
    super.key,
  });

  final WindForecast forecast;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final muted = TextStyle(color: colors.mutedInk);
    final tomorrow = forecast.tomorrow;
    final midnight = tomorrow.first.time;
    final date = toUkTime(midnight);
    // An old reading can leave that day in the past.
    final when = midnight.isAfter(now) ? 'tomorrow,' : 'on';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        Semantics(
          header: true,
          child: Text(
            'Wind power $when ${formatWeekday(date)} ${formatDay(date)}',
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth < 560
                ? (constraints.maxWidth - 16) / 2
                : 240.0;
            return Wrap(
              spacing: 16,
              runSpacing: 16,
              children: [
                SizedBox(
                  width: width,
                  child: _Outlook(
                    name: 'Our forecast',
                    color: colors.magenta,
                    hours: tomorrow,
                    value: (hour) => hour.ours,
                  ),
                ),
                SizedBox(
                  width: width,
                  child: _Outlook(
                    name: 'Official forecast',
                    color: colors.ink,
                    hours: tomorrow,
                    value: (hour) => hour.official,
                  ),
                ),
              ],
            );
          },
        ),
        Text(
          'This is what the wind could generate. The grid may pay some farms '
          'to turn down.',
          style: muted,
        ),
        const SizedBox(width: 320, child: ReadingTime.newest()),
      ],
    );
  }
}

class _Outlook extends StatelessWidget {
  const _Outlook({
    required this.name,
    required this.color,
    required this.hours,
    required this.value,
  });

  final String name;
  final Color color;
  final List<ForecastHour> hours;
  final double? Function(ForecastHour hour) value;

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(color: AppColors.of(context).mutedInk);
    final values = [for (final hour in hours) ?value(hour)];
    final complete = values.length == hours.length;
    var highest = 0;
    for (final (index, megawatts) in values.indexed) {
      if (megawatts > values[highest]) highest = index;
    }
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ChartKey.line(label: name, color: color),
          if (complete) ...[
            Text.rich(
              TextSpan(
                text: formatGigawatts(
                  values.reduce((a, b) => a + b) / values.length,
                ),
                children: [
                  TextSpan(
                    text: ' GW',
                    style: muted.copyWith(fontSize: 16, letterSpacing: 0),
                  ),
                ],
              ),
              style: const TextStyle(
                fontSize: 44,
                height: 1.2,
                fontWeight: FontWeight.w700,
                letterSpacing: -1.2,
              ),
            ),
            Text('On average', style: muted),
            Text(
              'Highest at ${formatUkClock(hours[highest].time)}, '
              '${formatGigawatts(values[highest])} GW',
              style: muted,
            ),
          ] else
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Not available',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
        ],
      ),
    );
  }
}
