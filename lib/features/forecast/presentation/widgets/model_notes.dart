import 'package:material_ui/material_ui.dart';

import '../../../../core/presentation/utils/format_time.dart';
import '../../../../core/presentation/widgets/note.dart';
import '../../domain/models/wind_model.dart';
import 'power_curve_chart.dart';

/// How our forecast is made, in plain words.
class ModelNotes extends StatelessWidget {
  const ModelNotes({required this.model, required this.farmCount, super.key});

  final WindModel model;
  final int farmCount;

  @override
  Widget build(BuildContext context) {
    // The week's model stops learning two days before the week begins.
    final learnedUntil = model.newest.from.subtract(const Duration(days: 3));
    final notes = [
      Note(
        'Wind',
        'A weather model from the European Centre for Medium-Range Weather '
            'Forecasts (ECMWF) gives the wind at the $farmCount wind farms on '
            'the map.',
      ),
      const Note(
        'Power',
        'Our model learned from past output how much power farms make at each '
            'wind speed, as a share of the most they make. In storms, turbines '
            'shut down to protect themselves. Storms are rare, so the curves '
            'are least certain above 20 m/s.',
      ),
      Note(
        'New wind farms',
        '${model.unfinished.length} of the farms are still being built. Our '
            'model works out how much of them is running from the last 30 days '
            'of output. Up to ${formatDate(learnedUntil)}, that was '
            '${(model.newest.share * 100).round()}%.',
      ),
      const Note(
        'Turned-down power',
        'When the cables cannot carry all the wind power, the grid pays some '
            'farms to stop. Neither forecast tries to predict that, so both '
            'are compared with what the wind could have generated.',
      ),
    ];
    final chart = PowerCurveChart(model: model);
    return LayoutBuilder(
      builder: (context, constraints) => constraints.maxWidth >= 760
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 48,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 16,
                    children: notes,
                  ),
                ),
                Expanded(child: chart),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 16,
              children: [...notes.take(2), chart, ...notes.skip(2)],
            ),
    );
  }
}
