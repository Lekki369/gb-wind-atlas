import 'dart:ui' show Offset;

import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../../../core/infrastructure/bundled_files.dart';
import '../../../../core/infrastructure/providers.dart';
import '../../domain/models/climate_report.dart';
import '../../domain/models/el_nino_impacts.dart';
import '../../domain/models/uk_wind_study.dart';
import '../../infrastructure/climate_repository.dart';

typedef ElNinoPage = ({
  ClimateReport report,
  ElNinoImpacts impacts,
  UkWindStudy ukWind,
  List<List<Offset>> land,
});

final climateRepositoryProvider = Provider<ClimateRepository>(
  (ref) => ClimateRepository(
    bundled: ref.watch(bundledFilesProvider),
    published: ref.watch(publishedFilesProvider),
  ),
);

/// Everything the El Niño screen needs.
final elNinoPageProvider = FutureProvider<ElNinoPage>((ref) async {
  final repository = ref.watch(climateRepositoryProvider);
  final (report, impacts, ukWind, land) = await (
    repository.report(),
    repository.impacts(),
    repository.ukWind(),
    _landOutlines(ref.watch(bundledFilesProvider)),
  ).wait;
  return (report: report, impacts: impacts, ukWind: ukWind, land: land);
});

/// Land outlines as longitude and latitude pairs.
Future<List<List<Offset>>> _landOutlines(BundledFiles bundled) async {
  final rings = await bundled.read('world_land');
  return [
    for (final ring in rings as List<Object?>)
      [
        for (final point in ring! as List<Object?>)
          if (point case [final num longitude, final num latitude])
            Offset(longitude.toDouble(), latitude.toDouble()),
      ],
  ];
}
