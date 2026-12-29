import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../../../core/infrastructure/providers.dart';
import '../../../grid_map/domain/models/wind.dart';
import '../../../grid_map/domain/models/wind_farm.dart';
import '../../../grid_map/presentation/providers/grid_map_providers.dart';
import '../../../grid_map/presentation/providers/weather_providers.dart';
import '../../../overview/presentation/providers/overview_notifier.dart';
import '../../domain/models/official_forecast.dart';
import '../../domain/models/turned_down.dart';
import '../../domain/models/wind_forecast.dart';
import '../../domain/models/wind_model.dart';
import '../../infrastructure/forecast_repository.dart';

final forecastRepositoryProvider = Provider<ForecastRepository>(
  (ref) => ForecastRepository(
    bundled: ref.watch(bundledFilesProvider),
    copies: ref.watch(copiesProvider),
    elexon: ref.watch(elexonServiceProvider),
    openMeteo: ref.watch(openMeteoServiceProvider),
    now: ref.watch(clockProvider),
  ),
);

final windModelProvider = FutureProvider<WindModel>(
  (ref) => ref.watch(forecastRepositoryProvider).model(),
);

final officialForecastProvider = FutureProvider<OfficialForecast>((ref) async {
  final from = await _replayStart(ref);
  final result = await ref.watch(forecastRepositoryProvider).official(from);
  return result.fold((failure) => throw failure, (forecast) => forecast);
}, retry: _retryTwice);

final dayAheadWindProvider = FutureProvider<FarmSpeeds>((ref) async {
  final from = await _replayStart(ref);
  final farms = await ref.watch(windFarmsProvider.future);
  final result = await ref
      .watch(forecastRepositoryProvider)
      .dayAheadWind(farms, from);
  return result.fold((failure) => throw failure, (speeds) => speeds);
}, retry: _retryTwice);

final turnedDownProvider = FutureProvider<TurnedDown>((ref) async {
  final from = await _replayStart(ref);
  final model = await ref.watch(windModelProvider.future);
  final result = await ref
      .watch(forecastRepositoryProvider)
      .turnedDown(model.units, from);
  return result.fold((failure) => throw failure, (value) => value);
}, retry: _retryTwice);

/// The midnight that the replay starts at. This asks for everything again after
/// each reading, and the repository decides what is worth downloading.
Future<DateTime> _replayStart(Ref ref) async {
  final (start, _) = await ref.watch(
    overviewProvider.selectAsync(
      (history) => (history.snapshots.first.start, history.fetchedAt),
    ),
  );
  return start;
}

Duration? _retryTwice(int count, Object _) =>
    count < 2 ? Duration(seconds: 10 << count) : null;

/// The comparison, with whatever has loaded so far.
final windForecastProvider = Provider<WindForecast?>((ref) {
  final history = ref.watch(overviewProvider).value;
  final farms = ref.watch(windFarmsProvider).value;
  if (history == null || farms == null) return null;
  return WindForecast.compare(
    history: history,
    farms: farms,
    model: ref.watch(windModelProvider).value,
    official: ref.watch(officialForecastProvider).value,
    turnedDown: ref.watch(turnedDownProvider).value,
    dayAheadWind: ref.watch(dayAheadWindProvider).value ?? const {},
    newestWind: ref.watch(_newestWindProvider),
  );
});

final _newestWindProvider = Provider<FarmSpeeds>((ref) {
  final weather = ref.watch(weatherProvider).value;
  final farms = ref.watch(windFarmsProvider).value;
  if (weather == null || farms == null) return const {};
  return {
    for (final MapEntry(key: time, value: hour) in weather.hours.entries)
      time: ?_speeds(farms, hour.farmWinds),
  };
});

List<double>? _speeds(List<WindFarm> farms, Map<String, Wind> winds) {
  final speeds = [for (final farm in farms) ?winds[farm.id]?.speed];
  return speeds.length == farms.length ? speeds : null;
}

/// The parts of the page that come from their own source.
enum ForecastPart {
  official('the official forecast'),
  dayAheadWind('the wind behind our past forecasts'),
  newestWind('the wind behind our newest forecast'),
  turnedDown('how much power was turned down');

  const ForecastPart(this.name);

  final String name;
}

/// Where each part comes from.
final forecastSources = <ForecastPart, FutureProvider<Object>>{
  ForecastPart.official: officialForecastProvider,
  ForecastPart.dayAheadWind: dayAheadWindProvider,
  ForecastPart.newestWind: weatherProvider,
  ForecastPart.turnedDown: turnedDownProvider,
};

typedef ForecastParts = ({Set<ForecastPart> loading, Set<ForecastPart> failed});

/// The parts that have nothing to show yet.
final forecastPartsProvider = Provider<ForecastParts>((ref) {
  final loading = <ForecastPart>{};
  final failed = <ForecastPart>{};
  for (final MapEntry(key: part, value: source) in forecastSources.entries) {
    final state = ref.watch(source);
    if (state.hasValue) continue;
    (state.hasError ? failed : loading).add(part);
  }
  return (loading: loading, failed: failed);
});
