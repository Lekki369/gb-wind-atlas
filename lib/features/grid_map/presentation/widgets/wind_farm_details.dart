import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/presentation/theme/app_theme.dart';
import '../../../../core/presentation/utils/format_number.dart';
import '../../../../core/domain/uk_time.dart';
import '../../../../core/presentation/utils/format_time.dart';
import '../../../../core/presentation/widgets/labeled_figure.dart';
import '../../../../core/presentation/widgets/open_meteo_link.dart';
import '../../../../core/presentation/widgets/source_link.dart';
import '../../../replay/presentation/providers/replay_notifier.dart';
import '../../domain/models/wind_farm.dart';
import '../providers/grid_map_providers.dart';
import '../providers/weather_providers.dart';

class WindFarmDetails extends ConsumerWidget {
  const WindFarmDetails({required this.farm, required this.onBack, super.key});

  final WindFarm farm;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final muted = text.bodyMedium?.copyWith(color: colors.mutedInk);
    final outputs = ref.watch(farmOutputsProvider);
    final output = outputs.megawatts[farm.id];
    final weather = ref.watch(selectedWeatherProvider);
    final wind = weather.hour?.farmWinds[farm.id];
    final start = ref.watch(selectedSnapshotProvider)?.start;
    final opened = farm.opened;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextButton.icon(
          onPressed: onBack,
          style: TextButton.styleFrom(padding: const EdgeInsets.only(right: 8)),
          icon: const Icon(Icons.arrow_back, size: 18),
          label: const Text('All of Great Britain'),
        ),
        Semantics(
          header: true,
          child: Text(farm.name, style: text.headlineMedium),
        ),
        // Directly under the name, so that it shows while the phone sheet is
        // closed.
        Text.rich(
          TextSpan(
            text: output == null
                ? (outputs.loading ? 'Loading' : 'No plan available')
                : formatMegawatts(output),
            children: [
              if (output != null)
                TextSpan(
                  text: ' MW planned',
                  style: TextStyle(fontSize: 18, color: colors.mutedInk),
                ),
            ],
          ),
          style: TextStyle(
            fontSize: output == null ? 22 : 32,
            height: 1.15,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.5,
          ),
        ),
        if (output != null)
          Text(
            '${(output / farm.capacity * 100).round()}% of its capacity',
            style: text.titleMedium,
          ),
        if (start != null)
          Text(
            '${formatUkClock(start)} to '
            '${formatUkClock(start.add(const Duration(minutes: 30)))}, '
            '${formatDay(toUkTime(start))}',
            style: muted,
          ),
        const SizedBox(height: 20),
        LabeledFigure(
          label: 'Wind speed 100 m up',
          value: wind == null
              ? (weather.loading ? 'Loading' : 'Not available')
              : formatWindSpeed(wind.speed),
          note: wind == null ? null : 'From the ${wind.compassPoint}',
        ),
        const SizedBox(height: 16),
        for (final (label, value) in [
          ('Location', farm.offshore ? 'Offshore' : 'Onshore'),
          ('Opened', opened == null ? 'Still being built' : '$opened'),
          ('Capacity', '${formatMegawatts(farm.capacity)} MW'),
          ('Turbines', '${farm.turbines}'),
          (
            'Average turbine',
            '${(farm.capacity / farm.turbines).toStringAsFixed(1)} MW',
          ),
        ])
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Expanded(child: Text(label, style: muted)),
                Text(value),
              ],
            ),
          ),
        const SizedBox(height: 16),
        Text(
          'The planned output is what the operator told the grid it would generate, '
          'not a measurement. The real output is lower when the grid asks a wind '
          'farm to turn down. The wind is from a weather model, not from '
          'instruments at the wind farm.',
          style: muted,
        ),
        const OpenMeteoLink(),
        SourceLink(
          label: 'Capacity and turbines: government planning database',
          uri: Uri.https(
            'www.gov.uk',
            '/government/publications/'
                'renewable-energy-planning-database-quarterly-extract',
          ),
        ),
      ],
    );
  }
}
