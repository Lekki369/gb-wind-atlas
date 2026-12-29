import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/presentation/layout/page_body.dart';
import '../../../../core/presentation/theme/app_theme.dart';
import '../../../../core/presentation/utils/format_time.dart';
import '../../../../core/presentation/widgets/load_failed.dart';
import '../../../../core/presentation/widgets/panel.dart';
import '../../../../core/presentation/widgets/source_link.dart';
import '../providers/climate_providers.dart';
import '../widgets/british_wind_link.dart';
import '../widgets/el_nino_headline.dart';
import '../widgets/impact_map.dart';
import '../widgets/strength_chart.dart';

class ElNinoScreen extends ConsumerWidget {
  const ElNinoScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(elNinoPageProvider)
        .when(
          loading: () => const Center(
            child: CircularProgressIndicator(semanticsLabel: 'Loading'),
          ),
          error: (error, _) => PageBody(
            children: [
              LoadFailed(
                error: error,
                onRetry: () => ref.invalidate(elNinoPageProvider),
              ),
            ],
          ),
          data: (page) => PageBody(
            children: [
              ElNinoHeadline(report: page.report, impacts: page.impacts),
              Panel(
                title: 'How it compares with past El Niños',
                subtitle:
                    'Sea temperature in the central Pacific, in °C above '
                    'normal. Each point is a three-month average.',
                child: StrengthChart(report: page.report),
              ),
              Panel(
                title: 'What it is causing around the world',
                subtitle:
                    'Checked on ${formatDate(page.impacts.reviewed)}. El Niño '
                    'makes these more likely. It is rarely the only cause.',
                child: ImpactMap(
                  impacts: page.impacts.impacts,
                  land: page.land,
                ),
              ),
              Panel(
                title: 'What it means for Britain’s wind',
                subtitle:
                    'El Niño can nudge the North Atlantic Oscillation (NAO), '
                    'and the NAO affects how windy Britain is.',
                child: BritishWindLink(report: page.report, study: page.ukWind),
              ),
              const _Sources(),
            ],
          ),
        );
  }
}

class _Sources extends StatelessWidget {
  const _Sources();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Ocean and NAO readings: NOAA Climate Prediction Center. Wind '
          'history: NASA POWER. Map outline: Natural Earth.',
          style: TextStyle(color: AppColors.of(context).mutedInk),
        ),
        Wrap(
          spacing: 16,
          children: [
            SourceLink(
              label: 'NOAA data',
              uri: Uri.https('www.cpc.ncep.noaa.gov', '/data/indices/'),
            ),
            SourceLink(
              label: 'NASA POWER',
              uri: Uri.https('power.larc.nasa.gov'),
            ),
          ],
        ),
      ],
    );
  }
}
