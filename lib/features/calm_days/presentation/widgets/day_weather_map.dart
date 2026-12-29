import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/presentation/theme/app_theme.dart';
import '../../../../core/presentation/widgets/open_meteo_link.dart';
import '../../../grid_map/domain/isobars.dart';
import '../../../grid_map/domain/models/weather_grid.dart';
import '../../../grid_map/presentation/providers/grid_map_providers.dart';
import '../../../grid_map/presentation/widgets/land_layer.dart';
import '../../../grid_map/presentation/widgets/pressure_centre_layer.dart';
import '../../../grid_map/presentation/widgets/pressure_layer.dart';
import '../../../grid_map/presentation/widgets/wind_layer.dart';
import '../providers/calm_days_providers.dart';

/// Air pressure and wind around Britain at midday on one day.
class DayWeatherMap extends HookConsumerWidget {
  const DayWeatherMap({required this.date, super.key});

  final DateTime date;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final weather = ref.watch(middayWeatherProvider(date));
    // The last map stays, faded, while the next one loads. It must not stay for
    // a day whose own map failed.
    final last = useRef<WeatherGrid?>(null);
    if (weather.value case final grid?) last.value = grid;
    final grid = weather.hasError ? null : last.value;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: AspectRatio(
            aspectRatio: 1.1,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(color: colors.sea),
                if (grid != null)
                  Opacity(
                    opacity: weather.hasValue ? 1 : 0.35,
                    child: _Map(grid: grid),
                  ),
                if (weather.isLoading)
                  const Center(
                    child: CircularProgressIndicator(
                      semanticsLabel: 'Loading the weather map',
                    ),
                  )
                else if (weather.hasError)
                  Center(
                    child: _Failed(
                      onRetry: () =>
                          ref.invalidate(middayWeatherProvider(date)),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Midday (UTC). The lines join places with the same air pressure, in '
          'hPa. The further apart they are, the lighter the wind. The arrows '
          'show the wind 100 m up.',
          style: TextStyle(color: colors.mutedInk, fontSize: 12),
        ),
        const Align(
          alignment: Alignment.centerLeft,
          child: OpenMeteoLink(small: true),
        ),
      ],
    );
  }
}

class _Map extends ConsumerWidget {
  const _Map({required this.grid});

  final WeatherGrid grid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final land = ref.watch(landProvider).value;
    final shape = grid.shape;
    final lines = drawIsobars(grid);
    final centres = findCentres(grid);
    return ExcludeSemantics(
      child: LayoutBuilder(
        builder: (context, constraints) => FlutterMap(
          // The first view is the only one, so a new size needs a new map.
          key: ValueKey(constraints.biggest),
          options: MapOptions(
            initialCameraFit: CameraFit.insideBounds(
              bounds: LatLngBounds(shape.southWest, shape.northEast),
            ),
            backgroundColor: AppColors.of(context).sea,
            backgroundGridOptions: null,
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.none,
            ),
          ),
          children: [
            if (land != null) LandLayer(land: land),
            PressureLayer(lines: lines),
            WindLayer(grid: grid),
            PressureCentreLayer(centres: centres),
          ],
        ),
      ),
    );
  }
}

class _Failed extends StatelessWidget {
  const _Failed({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.of(context).surface,
    borderRadius: BorderRadius.circular(8),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 12,
        children: [
          const Text('The weather map could not be loaded.'),
          OutlinedButton(onPressed: onRetry, child: const Text('Try again')),
        ],
      ),
    ),
  );
}
