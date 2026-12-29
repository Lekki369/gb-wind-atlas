import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../../../core/infrastructure/providers.dart';
import '../../../grid_map/domain/models/weather_grid.dart';
import '../../domain/models/calm_record.dart';
import '../../infrastructure/calm_days_repository.dart';

final calmDaysRepositoryProvider = Provider<CalmDaysRepository>(
  (ref) => CalmDaysRepository(
    bundled: ref.watch(bundledFilesProvider),
    published: ref.watch(publishedFilesProvider),
    weather: ref.watch(openMeteoServiceProvider),
  ),
);

final calmRecordProvider = FutureProvider<CalmRecord>(
  (ref) => ref.watch(calmDaysRepositoryProvider).record(),
);

/// The weather around Britain at midday on one day.
final middayWeatherProvider = FutureProvider.autoDispose
    .family<WeatherGrid, DateTime>((ref, date) async {
      // Leaves out days that the reader only steps past.
      await Future<void>.delayed(const Duration(milliseconds: 250));
      if (!ref.mounted) throw StateError('No longer needed.');
      final weather = await ref
          .watch(calmDaysRepositoryProvider)
          .middayWeather(date);
      // Going back to a day does not download it again.
      ref.keepAlive();
      return weather;
    }, retry: (_, _) => null);
