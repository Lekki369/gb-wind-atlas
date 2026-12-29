import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/infrastructure/providers.dart';
import '../../../../core/presentation/layout/page_body.dart';
import '../../../../core/presentation/theme/app_theme.dart';
import '../../../../core/presentation/widgets/load_failed.dart';
import '../../../../core/presentation/widgets/open_meteo_link.dart';
import '../../../../core/presentation/widgets/panel.dart';
import '../../../../core/presentation/widgets/past_data_links.dart';
import '../../../../core/presentation/widgets/source_link.dart';
import '../../domain/models/calm_record.dart';
import '../../domain/models/wind_day.dart';
import '../providers/calm_days_providers.dart';
import '../widgets/calm_calendar.dart';
import '../widgets/calm_headline.dart';
import '../widgets/calm_notes.dart';
import '../widgets/day_details.dart';
import '../widgets/years_chart.dart';

/// The days when the wind made little, and the weather behind them.
class CalmDaysScreen extends ConsumerWidget {
  const CalmDaysScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(calmRecordProvider)
      .when(
        loading: () => const Center(
          child: CircularProgressIndicator(semanticsLabel: 'Loading'),
        ),
        error: (error, _) => PageBody(
          children: [
            LoadFailed(
              error: error,
              onRetry: () => ref.invalidate(calmRecordProvider),
            ),
          ],
        ),
        data: (record) => _CalmDays(record: record),
      );
}

class _CalmDays extends HookWidget {
  const _CalmDays({required this.record});

  final CalmRecord record;

  @override
  Widget build(BuildContext context) {
    final fleet = useState(Fleet.then);
    // The calmest day of the year is the most telling one to open first.
    DateTime calmestOf(int year) =>
        (record.year(year, fleet.value).calmest ??
                record.year(year, fleet.value).days.last)
            .date;
    final date = useState(calmestOf(record.mainYear));
    final year = useMemoized(() => record.year(date.value.year, fleet.value), [
      record,
      date.value.year,
      fleet.value,
    ]);

    return PageBody(
      children: [
        CalmHeadline(record: record),
        Panel(
          title: 'Day by day',
          subtitle:
              'The colours show how much of Britain’s electricity came from '
              'the wind. Choose a day to see its weather below.',
          child: CalmCalendar(
            years: record.years,
            year: year,
            selected: date.value,
            onYear: (year) => date.value = calmestOf(year),
            onFleet: (value) => fleet.value = value,
            onDay: (day) => date.value = day,
          ),
        ),
        Panel(
          child: DayDetails(
            day: record.on(date.value)!,
            year: year,
            onStep: (days) {
              final target = date.value.add(Duration(days: days));
              return record.on(target) == null
                  ? null
                  : () => date.value = target;
            },
          ),
        ),
        Panel(
          title: 'Calm days each year',
          child: YearsChart(record: record),
        ),
        Panel(
          title: 'How to read this page',
          child: CalmNotes(record: record),
        ),
        const _Sources(),
      ],
    );
  }
}

class _Sources extends ConsumerWidget {
  const _Sources();

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'The idea of a calendar of calm days comes from StromNetz Live, by '
        'Mikhail Solovev. Power: National Energy System Operator (NESO). '
        '$nesoCredit Past weather: ERA5. '
        '${era5Credit(ref.watch(clockProvider)())}',
        style: TextStyle(color: AppColors.of(context).mutedInk),
      ),
      Wrap(
        spacing: 16,
        children: [
          const StromNetzLiveLink(),
          const NesoLicenceLink(),
          SourceLink(
            label: 'ERA5',
            uri: Uri.https(
              'cds.climate.copernicus.eu',
              '/datasets/reanalysis-era5-single-levels',
            ),
          ),
          const OpenMeteoLink(),
          SourceLink(
            label: 'Lamb weather types',
            uri: Uri.https('crudata.uea.ac.uk', '/cru/data/lwt/'),
          ),
        ],
      ),
    ],
  );
}
