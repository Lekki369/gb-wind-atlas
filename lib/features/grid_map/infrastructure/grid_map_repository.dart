import 'package:latlong2/latlong.dart';

import '../../../core/infrastructure/bundled_files.dart';
import '../../../core/infrastructure/elexon_service.dart';
import '../domain/models/wind_farm.dart';

typedef Outline = List<LatLng>;
typedef Land = ({List<Outline> greatBritain, List<Outline> elsewhere});

final class GridMapRepository {
  const GridMapRepository({required this.bundled, required this.service});

  final BundledFiles bundled;
  final ElexonService service;

  Future<Land> land() async {
    if (await bundled.read('gb_map') case {
      'gb': final List<Object?> gb,
      'other': final List<Object?> other,
    }) {
      return (
        greatBritain: gb.map(_outline).toList(growable: false),
        elsewhere: other.map(_outline).toList(growable: false),
      );
    }
    throw const FormatException('Invalid map outline file.');
  }

  /// Every wind turbine mapped in Great Britain.
  Future<List<LatLng>> turbines() async {
    final rows = await bundled.read('turbines');
    return [
      for (final row in rows as List<Object?>)
        if (row case [final num latitude, final num longitude])
          LatLng(latitude.toDouble(), longitude.toDouble()),
    ];
  }

  /// The largest farm first.
  Future<List<WindFarm>> windFarms() async {
    if (await bundled.read('wind_farms') case {
      'farms': final List<Object?> farms,
    }) {
      return farms.map(_windFarm).toList(growable: false);
    }
    throw const FormatException('Invalid wind farm file.');
  }

  /// What [farms] planned to generate on the UTC day that starts at [day].
  Future<PlannedOutput> plannedOutput(
    DateTime day,
    List<WindFarm> farms,
  ) async {
    final levels = await service.fetchPlannedOutput(
      units: [for (final farm in farms) ...farm.units],
      from: day,
      to: day.add(const Duration(hours: 23, minutes: 30)),
    );
    // A unit can change level within a half hour, so average by the minute.
    final sums = <(String, DateTime), ({int minutes, double total})>{};
    for (final level in levels) {
      final key = (level.unit, _halfHourStart(level.from));
      final minutes = level.to.difference(level.from).inMinutes;
      final sum = sums[key] ?? (minutes: 0, total: 0.0);
      sums[key] = (
        minutes: sum.minutes + minutes,
        total: sum.total + (level.startLevel + level.endLevel) / 2 * minutes,
      );
    }
    double? unitOutput(String unit, DateTime start) {
      final sum = sums[(unit, start)];
      return sum == null || sum.minutes < 30 ? null : sum.total / sum.minutes;
    }

    final starts = [
      for (var i = 0; i < 48; i++) day.add(Duration(minutes: 30 * i)),
    ];
    return {
      for (final farm in farms)
        farm.id: {
          for (final start in starts)
            if ([for (final unit in farm.units) unitOutput(unit, start)]
                case final outputs when !outputs.contains(null))
              start: outputs.fold(0.0, (total, output) => total + output!),
        },
    };
  }

  DateTime _halfHourStart(DateTime time) =>
      time.subtract(Duration(minutes: time.minute % 30));

  Outline _outline(Object? ring) => [
    for (final point in ring! as List<Object?>)
      if (point case [final num longitude, final num latitude])
        LatLng(latitude.toDouble(), longitude.toDouble()),
  ];

  WindFarm _windFarm(Object? row) {
    if (row case {
      'id': final String id,
      'name': final String name,
      'latitude': final num latitude,
      'longitude': final num longitude,
      'offshore': final bool offshore,
      'capacity': final int capacity,
      'turbines': final int turbines,
      'opened': final int? opened,
      'units': final List<Object?> units,
    }) {
      return WindFarm(
        id: id,
        name: name,
        position: LatLng(latitude.toDouble(), longitude.toDouble()),
        offshore: offshore,
        capacity: capacity,
        turbines: turbines,
        opened: opened,
        units: units.cast<String>().toList(growable: false),
      );
    }
    throw const FormatException('Invalid wind farm.');
  }
}
