import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/presentation/utils/format_number.dart';
import '../../../../core/presentation/widgets/labeled_figure.dart';
import '../../../grid_map/presentation/providers/weather_providers.dart';
import '../../domain/models/generation_snapshot.dart';

/// Demand, trade with other countries, the price and the weather behind the wind
/// power, all for the same half hour.
class SystemFigures extends ConsumerWidget {
  const SystemFigures({required this.snapshot, super.key});

  final GenerationSnapshot snapshot;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final imports = snapshot.netImports;
    final windSpeed = ref.watch(averageWindSpeedProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 16,
          children: [
            Expanded(
              child: LabeledFigure(
                label: 'Grid demand',
                value: _power(snapshot.demand),
              ),
            ),
            Expanded(
              child: LabeledFigure(
                label: switch (imports) {
                  null => 'Net trade',
                  < 0 => 'Net exports',
                  _ => 'Net imports',
                },
                value: _power(imports?.abs()),
              ),
            ),
          ],
        ),
        LabeledFigure(
          label: 'Wholesale price',
          value: switch (snapshot.price) {
            null => 'Not reported',
            final price => '${formatPounds(price)} per MWh',
          },
        ),
        LabeledFigure(
          label: 'Average wind at the farms',
          value: windSpeed != null
              ? formatWindSpeed(windSpeed)
              : ref.watch(selectedWeatherProvider).loading
              ? 'Loading'
              : 'Not available',
          note: '100 m up, from a weather model',
        ),
      ],
    );
  }

  static String _power(int? megawatts) =>
      megawatts == null ? 'Not reported' : '${formatGigawatts(megawatts)} GW';
}
