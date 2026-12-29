import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/infrastructure/providers.dart';
import '../../../../core/presentation/layout/page_body.dart';
import '../../../../core/presentation/theme/app_theme.dart';
import '../../../../core/presentation/widgets/elexon_licence_link.dart';
import '../../../../core/presentation/widgets/open_meteo_link.dart';
import '../../../../core/presentation/widgets/panel.dart';
import '../../../../core/presentation/widgets/source_link.dart';
import '../../../grid_map/presentation/providers/grid_map_providers.dart';
import '../../../overview/presentation/providers/overview_notifier.dart';
import '../../../overview/presentation/widgets/reading_builder.dart';
import '../providers/forecast_providers.dart';
import '../widgets/forecast_chart.dart';
import '../widgets/forecast_scores.dart';
import '../widgets/missing_parts.dart';
import '../widgets/model_notes.dart';
import '../widgets/tomorrow_headline.dart';

/// Our wind forecast beside the official one and what really happened.
class ForecastScreen extends ConsumerWidget {
  const ForecastScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final delayed = ref.watch(overviewProvider).value?.isDelayed(now) ?? false;
    final forecast = ref.watch(windForecastProvider);
    final model = ref.watch(windModelProvider).value;
    final farms = ref.watch(windFarmsProvider).value;
    return PageBody(
      onRefresh: ref.read(overviewProvider.notifier).refresh,
      children: [
        // Shows why there is nothing yet when output has not loaded.
        ReadingBuilder(
          builder: (_) => forecast == null
              ? const SizedBox.shrink()
              : TomorrowHeadline(forecast: forecast, now: now),
        ),
        if (forecast != null) ...[
          Panel(
            title: 'Forecast and output',
            subtitle:
                'In GW. Turned down is wind power that the grid told farms not '
                'to make. Up to the latest reading, each line is the forecast '
                'made about a day ahead. After that, it is the latest forecast.',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const MissingParts(),
                ForecastChart(forecast: forecast, delayed: delayed),
              ],
            ),
          ),
          if (model != null && farms != null) ...[
            Panel(
              title: 'Which forecast was closer?',
              subtitle:
                  'The average error is how far a forecast was from what the '
                  'wind could have generated, hour by hour. The bias shows '
                  'whether it was usually too high or too low.',
              child: ForecastScores(forecast: forecast, test: model.test),
            ),
            Panel(
              title: 'How our forecast works',
              child: ModelNotes(model: model, farmCount: farms.length),
            ),
          ],
          const _Sources(),
        ],
      ],
    );
  }
}

class _Sources extends ConsumerWidget {
  const _Sources();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'The National Energy System Operator (NESO) makes the official '
          'forecast. Elexon publishes it, along with output and turned-down '
          'power. ${elexonCredit(ref.watch(clockProvider)())}',
          style: TextStyle(color: AppColors.of(context).mutedInk),
        ),
        Wrap(
          spacing: 16,
          children: [
            const ElexonLicenceLink(),
            const OpenMeteoLink(),
            SourceLink(
              label: 'About NESO',
              uri: Uri.https('www.neso.energy', '/'),
            ),
          ],
        ),
      ],
    );
  }
}
