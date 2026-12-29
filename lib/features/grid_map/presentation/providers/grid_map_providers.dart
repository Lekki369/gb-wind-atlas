import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../../../core/infrastructure/providers.dart';
import '../../../overview/presentation/providers/overview_notifier.dart';
import '../../../replay/presentation/providers/replay_notifier.dart';
import '../../domain/models/wind_farm.dart';
import '../../infrastructure/grid_map_repository.dart';

final gridMapRepositoryProvider = Provider<GridMapRepository>(
  (ref) => GridMapRepository(
    bundled: ref.watch(bundledFilesProvider),
    service: ref.watch(elexonServiceProvider),
  ),
);

final landProvider = FutureProvider<Land>(
  (ref) => ref.watch(gridMapRepositoryProvider).land(),
);

final turbinesProvider = FutureProvider<List<LatLng>>(
  (ref) => ref.watch(gridMapRepositoryProvider).turbines(),
);

final windFarmsProvider = FutureProvider<List<WindFarm>>(
  (ref) => ref.watch(gridMapRepositoryProvider).windFarms(),
);

/// Planned output for one UTC day.
final plannedOutputProvider = FutureProvider.family<PlannedOutput, DateTime>((
  ref,
  day,
) async {
  // The newest day is still filling up, so load it again with each reading.
  ref.watch(
    overviewProvider.select((overview) {
      final newest = overview.value?.latest.start;
      return newest != null && _utcDay(newest) == day ? newest : null;
    }),
  );
  final farms = await ref.watch(windFarmsProvider.future);
  return ref.watch(gridMapRepositoryProvider).plannedOutput(day, farms);
}, retry: (count, _) => count < 3 ? Duration(seconds: 2 << count) : null);

/// Planned megawatts by farm ID. A farm without a plan is absent.
typedef FarmOutputs = ({Map<String, double> megawatts, bool loading});

/// The plans for the half hour on screen.
final farmOutputsProvider = Provider<FarmOutputs>((ref) {
  final start = ref.watch(selectedSnapshotProvider.select((s) => s?.start));
  if (start == null) return (megawatts: const {}, loading: true);
  final day = _utcDay(start);

  // Load the next day early so that a replay does not stall at midnight.
  final playing = ref.watch(replayProvider.select((replay) => replay.playing));
  final newest = ref.watch(
    overviewProvider.select((overview) => overview.value?.latest.start),
  );
  final tomorrow = day.add(const Duration(days: 1));
  if (playing && newest != null && !tomorrow.isAfter(newest)) {
    ref.watch(plannedOutputProvider(tomorrow));
  }

  final plan = ref.watch(plannedOutputProvider(day));
  return (
    megawatts: {
      for (final MapEntry(key: farm, value: outputs)
          in (plan.value ?? const {}).entries)
        farm: ?outputs[start],
    },
    loading: !plan.hasValue && !plan.hasError,
  );
});

DateTime _utcDay(DateTime time) {
  final utc = time.toUtc();
  return DateTime.utc(utc.year, utc.month, utc.day);
}
