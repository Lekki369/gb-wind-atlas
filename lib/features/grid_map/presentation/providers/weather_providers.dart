import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../../../core/infrastructure/providers.dart';
import '../../../overview/presentation/providers/overview_notifier.dart';
import '../../../replay/presentation/providers/replay_notifier.dart';
import '../../domain/isobars.dart';
import '../../domain/models/weather_history.dart';
import '../../infrastructure/weather_repository.dart';
import 'grid_map_providers.dart';

final weatherRepositoryProvider = Provider<WeatherRepository>(
  (ref) => WeatherRepository(
    service: ref.watch(openMeteoServiceProvider),
    copies: ref.watch(copiesProvider),
    now: ref.watch(clockProvider),
  ),
);

final weatherProvider = FutureProvider<WeatherHistory>((ref) async {
  // Asks again after each reading. The repository downloads only when its copy
  // is a few hours old.
  await ref.watch(overviewProvider.selectAsync((history) => history.fetchedAt));
  final farms = await ref.watch(windFarmsProvider.future);
  final result = await ref.watch(weatherRepositoryProvider).latest(farms);
  return result.fold((failure) => throw failure, (weather) => weather);
}, retry: (count, _) => count < 2 ? Duration(seconds: 10 << count) : null);

typedef SelectedWeather = ({WeatherHour? hour, bool loading});

/// The weather for the half hour on screen.
final selectedWeatherProvider = Provider<SelectedWeather>((ref) {
  final start = ref.watch(selectedSnapshotProvider.select((s) => s?.start));
  final weather = ref.watch(weatherProvider);
  return (
    hour: start == null ? null : weather.value?.during(start),
    loading: !weather.hasValue && !weather.hasError,
  );
});

final isobarsProvider = Provider<List<Isobar>>((ref) {
  final grid = ref.watch(selectedWeatherProvider.select((s) => s.hour?.grid));
  return grid == null ? const [] : drawIsobars(grid);
});

/// The mean wind speed at the farms on the map, counting each farm by its
/// capacity. Null unless every farm has a value.
final averageWindSpeedProvider = Provider<double?>((ref) {
  final farms = ref.watch(windFarmsProvider).value ?? const [];
  final winds = ref.watch(selectedWeatherProvider).hour?.farmWinds ?? const {};
  var weighted = 0.0;
  var capacity = 0;
  for (final farm in farms) {
    final wind = winds[farm.id];
    if (wind == null) return null;
    weighted += wind.speed * farm.capacity;
    capacity += farm.capacity;
  }
  return capacity == 0 ? null : weighted / capacity;
});
