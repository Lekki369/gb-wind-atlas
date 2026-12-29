import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/presentation/theme/app_theme.dart';
import '../../../../core/presentation/utils/format_number.dart';
import '../../../../core/domain/uk_time.dart';
import '../../../../core/presentation/utils/format_time.dart';
import '../../../../core/presentation/widgets/source_link.dart';
import '../../../overview/presentation/providers/overview_notifier.dart';
import '../../domain/models/climate_report.dart';
import '../../domain/models/uk_wind_study.dart';
import 'wind_comparison_chart.dart';

/// The chain from El Niño to the NAO to British wind, and how strong it is.
class BritishWindLink extends ConsumerWidget {
  const BritishWindLink({required this.report, required this.study, super.key});

  final ClimateReport report;
  final UkWindStudy study;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final muted = AppColors.of(context).mutedInk;
    final wind = ref.watch(overviewProvider).value?.latest;
    final nao = report.recentNao;
    final steps = [
      _Step(
        label: 'El Niño',
        value: '${formatSigned(report.weekly.last.value)} °C',
        detail: 'Pacific, week of ${formatDay(report.weekly.last.date)}',
      ),
      _Step(
        label: 'NAO, last 30 days',
        value: formatSigned(nao),
        detail:
            '${nao >= 0 ? 'Favours' : 'Works against'} strong westerly winds. '
            'To ${formatDay(report.naoDaily.last.date)}',
      ),
      _Step(
        label: 'British wind now',
        value: wind == null
            ? 'Not available'
            : '${formatGigawatts(wind.wind!)} GW',
        detail: wind == null
            ? 'Open “Wind now” to try again'
            : 'At ${formatUkClock(wind.end)}, '
                  '${formatDay(toUkTime(wind.end))}',
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 640;
            final children = [
              for (final (index, step) in steps.indexed) ...[
                if (index > 0)
                  Icon(
                    wide ? Icons.arrow_forward : Icons.arrow_downward,
                    color: muted,
                  ),
                if (wide) Expanded(child: step) else step,
              ],
            ];
            return wide
                ? Row(spacing: 16, children: children)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 8,
                    children: children,
                  );
          },
        ),
        const SizedBox(height: 28),
        Text('The direct link is weak', style: text.titleMedium),
        const SizedBox(height: 4),
        Text(
          'The NAO clearly changes British wind. Strong El Niño winters have '
          'gone both ways, and there are only five of them here, so nobody can '
          'say this El Niño caused today’s wind.',
          style: text.bodyMedium,
        ),
        const SizedBox(height: 20),
        WindComparisonChart(study: study),
        const SizedBox(height: 16),
        Text(
          'The Met Office lists El Niño as one factor that can raise the risk '
          'of a colder British winter.',
          style: text.bodyMedium,
        ),
        Wrap(
          spacing: 16,
          children: [
            SourceLink(
              label: 'Met Office on El Niño',
              uri: Uri.https(
                'weather.metoffice.gov.uk',
                '/learn-about/weather/oceans/el-nino',
              ),
            ),
            SourceLink(
              label: 'Met Office three-month outlook',
              uri: Uri.https(
                'www.metoffice.gov.uk',
                '/services/government/contingency-planners',
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.label, required this.value, required this.detail});

  final String label;
  final String value;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(color: AppColors.of(context).mutedInk);
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: muted),
          Text(value, style: Theme.of(context).textTheme.headlineMedium),
          Text(detail, style: muted),
        ],
      ),
    );
  }
}
