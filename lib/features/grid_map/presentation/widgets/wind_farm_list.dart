import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/presentation/theme/app_theme.dart';
import '../../../../core/presentation/utils/format_number.dart';
import '../../domain/models/wind_farm.dart';
import '../providers/grid_map_providers.dart';
import '../providers/weather_providers.dart';
import 'wind_layer.dart';

/// The farms on the map, largest first, for reading or choosing without it.
class WindFarmList extends ConsumerWidget {
  const WindFarmList({required this.onSelected, super.key});

  final ValueChanged<WindFarm> onSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final muted = TextStyle(color: AppColors.of(context).mutedInk);
    final farms = ref.watch(windFarmsProvider).value ?? const [];
    final outputs = ref.watch(farmOutputsProvider).megawatts;
    final winds =
        ref.watch(selectedWeatherProvider).hour?.farmWinds ?? const {};
    return Column(
      children: [
        for (final farm in farms)
          InkWell(
            onTap: () => onSelected(farm),
            borderRadius: BorderRadius.circular(6),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                spacing: 8,
                children: [
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        text: farm.name,
                        children: [
                          if (farm.opened == null)
                            TextSpan(text: '  being built', style: muted),
                          if (winds[farm.id] case final wind?)
                            TextSpan(
                              text: '\n${describeWind(wind)}',
                              style: muted,
                            ),
                        ],
                      ),
                    ),
                  ),
                  Text.rich(
                    TextSpan(
                      text: switch (outputs[farm.id]) {
                        null => 'No plan',
                        final output => formatMegawatts(output),
                      },
                      children: [
                        TextSpan(
                          text: ' of ${formatMegawatts(farm.capacity)}',
                          style: muted,
                        ),
                      ],
                    ),
                    style: const TextStyle(
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  Icon(Icons.chevron_right, size: 18, color: muted.color),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
