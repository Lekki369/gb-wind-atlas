import 'package:latlong2/latlong.dart';

import '../../../core/domain/failures/failure.dart';
import '../../../core/infrastructure/bundled_files.dart';
import '../../../core/infrastructure/open_meteo_service.dart';
import '../../../core/infrastructure/published_files.dart';
import '../../grid_map/domain/models/weather_grid.dart';
import '../../grid_map/domain/models/wind.dart';
import '../domain/models/calm_record.dart';
import '../domain/models/weather_type.dart';
import '../domain/models/wind_day.dart';

final class CalmDaysRepository {
  const CalmDaysRepository({
    required this.bundled,
    required this.published,
    required this.weather,
  });

  /// Few enough points to open about 16 days a minute, because Open-Meteo counts
  /// each one as a call and allows 600. The pressure between them is typically
  /// about 0.4 hPa out.
  static const _mapShape = GridShape(
    southWest: LatLng(44, -24),
    rows: 6,
    columns: 6,
    latitudeStep: 4,
    longitudeStep: 7,
  );

  final BundledFiles bundled;
  final PublishedFiles published;
  final OpenMeteoService weather;

  /// The published record, or the bundled one when it cannot be read.
  Future<CalmRecord> record() async {
    if (await published.read('calm_days') case final record?) {
      try {
        return _record(record);
      } on FormatException {
        // The page shows the record's newest day, so an old one is visible.
      }
    }
    return _record(await bundled.read('calm_days'));
  }

  /// Wind and air pressure around Britain at midday UTC.
  Future<WeatherGrid> middayWeather(DateTime date) async {
    final places = await weather.fetchPastDay(
      places: _mapShape.points,
      day: date,
    );
    final winds = <Wind>[];
    final pressures = <double>[];
    for (final place in places) {
      final speed = place.windSpeed.elementAtOrNull(12);
      final from = place.windFrom.elementAtOrNull(12);
      final pressure = place.pressure.elementAtOrNull(12);
      if (speed == null || from == null || pressure == null) {
        throw const UnexpectedResponse();
      }
      winds.add(Wind(speed: speed, from: from));
      pressures.add(pressure);
    }
    return WeatherGrid(shape: _mapShape, winds: winds, pressures: pressures);
  }

  CalmRecord _record(Object? body) {
    if (body case {
      'first': final String first,
      'model': {
        'made': final String made,
        'supply': final List<Object?> supplyByMonth,
        'test': {
          'days': final int testDays,
          'error': final int error,
          'average': final int average,
          'calm': final int calm,
          'found': final int found,
          'falseAlarms': final int falseAlarms,
        },
      },
      'days': {
        'wind': final List<Object?> wind,
        'solar': final List<Object?> solar,
        'supply': final List<Object?> supply,
        'today': final List<Object?> windToday,
        'speed': final List<Object?> speed,
        'weather': final String weather,
      },
    }) {
      final types = weather.split(' ');
      final columns = [wind, solar, supply, windToday, speed, types];
      if (wind.isNotEmpty &&
          columns.every((column) => column.length == wind.length) &&
          supplyByMonth.length == 12) {
        final from = DateTime.parse('${first}T00:00:00Z');
        return CalmRecord(
          fleetMonth: DateTime.parse('$made-01'),
          test: (
            days: testDays,
            error: error,
            average: average,
            calm: calm,
            found: found,
            falseAlarms: falseAlarms,
          ),
          days: [
            for (var i = 0; i < wind.length; i++)
              if (from.add(Duration(days: i)) case final date)
                WindDay(
                  date: date,
                  wind: _number(wind[i])?.round(),
                  solar: _number(solar[i])?.round(),
                  supply: _number(supply[i])?.round(),
                  windToday: _number(windToday[i])?.round(),
                  supplyToday: _number(supplyByMonth[date.month - 1])!.round(),
                  windSpeed: _number(speed[i])?.toDouble(),
                  weather: types[i] == '-' ? null : WeatherType.parse(types[i]),
                ),
          ],
        );
      }
    }
    throw const FormatException('Invalid record of calm days.');
  }

  static num? _number(Object? value) => switch (value) {
    null => null,
    final num number => number,
    _ => throw const FormatException('Invalid number in the calm days.'),
  };
}
