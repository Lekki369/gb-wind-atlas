import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../../overview/presentation/providers/overview_notifier.dart';
import '../../../replay/presentation/providers/replay_notifier.dart';
import '../../domain/models/market_day.dart';

/// Every day in the replay, oldest first.
final marketDaysProvider = Provider<List<MarketDay>>((ref) {
  final history = ref.watch(overviewProvider).value;
  return history == null ? const [] : MarketDay.split(history.snapshots);
});

/// The day that contains the half hour on screen.
final selectedDayProvider = Provider<MarketDay?>((ref) {
  final time = ref.watch(selectedSnapshotProvider.select((s) => s?.start));
  if (time == null) return null;
  return ref
      .watch(marketDaysProvider)
      .where((day) => day.contains(time))
      .firstOrNull;
});
