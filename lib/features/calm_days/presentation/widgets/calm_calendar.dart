import 'package:material_ui/material_ui.dart';

import '../../../../core/presentation/utils/format_number.dart';
import '../../../../core/presentation/utils/format_time.dart';
import '../../../../core/presentation/widgets/data_table_tile.dart';
import '../../domain/models/calm_record.dart';
import '../../domain/models/wind_day.dart';
import 'day_square.dart';
import 'year_calendar.dart';
import 'year_stepper.dart';

/// A year of days, with the choice of year and of wind farms above it.
class CalmCalendar extends StatelessWidget {
  const CalmCalendar({
    required this.years,
    required this.year,
    required this.selected,
    required this.onYear,
    required this.onFleet,
    required this.onDay,
    super.key,
  });

  final List<int> years;
  final CalmYear year;
  final DateTime selected;
  final ValueChanged<int> onYear;
  final ValueChanged<Fleet> onFleet;
  final ValueChanged<DateTime> onDay;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 24,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            YearStepper(years: years, selected: year.year, onSelected: onYear),
            SegmentedButton<Fleet>(
              showSelectedIcon: false,
              segments: [
                for (final fleet in Fleet.values)
                  ButtonSegment(
                    value: fleet,
                    label: Text(fleet.label, textAlign: TextAlign.center),
                  ),
              ],
              selected: {year.fleet},
              onSelectionChanged: (value) => onFleet(value.single),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(_summary, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 16),
        CalendarKey(fleet: year.fleet),
        const SizedBox(height: 12),
        YearCalendar(year: year, selected: selected, onSelected: onDay),
        DataTableTile(
          title: 'List the calm days',
          columns: const [
            'Day',
            'From wind',
            'Wind power',
            'Wind speed',
            'Weather',
          ],
          rows: [
            for (final day in year.calmDays)
              [
                '${formatWeekday(day.date)} ${formatDay(day.date)}',
                formatPercent(day.share(year.fleet)!),
                '${formatGigawatts(switch (year.fleet) {
                  Fleet.then => day.wind!,
                  Fleet.today => day.windToday!,
                })} GW',
                switch (day.windSpeed) {
                  null => 'Not known yet',
                  final speed => formatWindSpeed(speed),
                },
                day.weather?.name ?? 'Not known yet',
              ],
          ],
        ),
      ],
    );
  }

  String get _summary {
    final calm = year.calmDays.length;
    final count = calm == 1 ? '1 calm day' : '$calm calm days';
    final spell = switch (year.longestSpell) {
      (:final from, :final days) when days > 1 =>
        '$days days, from ${formatDay(from)}.',
      _ => null,
    };
    return switch (year.fleet) {
      Fleet.then => [
        year.isOver
            ? '${year.year} had $count'
            : '${year.year} has had $count so far',
        switch (year.dark) {
          0 => '.',
          1 => ', and 1 was dark too.',
          final dark => ', and $dark were dark too.',
        },
        if (spell != null) ' The longest spell was $spell',
      ],
      Fleet.today => [
        'With today’s wind farms, ${year.year} would have had $count.',
        if (spell != null) ' The longest spell would have been $spell',
      ],
    }.join();
  }
}
