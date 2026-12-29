import 'package:latlong2/latlong.dart';

import 'json_client.dart';

/// One place's weather, hour by hour. A value the model left out is null.
typedef HourlyWeather = ({
  List<double?> windSpeed,
  List<double?> windFrom,
  List<double?> pressure,
});

/// Open-Meteo's free weather APIs. They need no key, allow browser calls and are
/// for non-commercial use.
final class OpenMeteoService {
  const OpenMeteoService(this._json);

  static const _hourly = 'wind_speed_100m,wind_direction_100m,pressure_msl';

  final JsonClient _json;

  /// Wind 100 m up, in metres per second and degrees, and sea-level pressure in
  /// hPa, from the start of UTC day [from] to the end of [to]. The results are
  /// in the order of [places].
  ///
  /// Each place counts as one call towards the limit of 10,000 a day.
  Future<List<HourlyWeather>> fetchHourly({
    required List<LatLng> places,
    required DateTime from,
    required DateTime to,
  }) async {
    final rows = await _rows(
      host: 'api.open-meteo.com',
      hourly: _hourly,
      places: places,
      from: from,
      to: to,
    );
    return rows.map(_weather).toList(growable: false);
  }

  /// The same for one UTC day in the past, from yesterday back to 1940.
  Future<List<HourlyWeather>> fetchPastDay({
    required List<LatLng> places,
    required DateTime day,
  }) async {
    final rows = await _rows(
      host: 'archive-api.open-meteo.com',
      path: '/v1/archive',
      // The newest model that has the day.
      model: 'best_match',
      hourly: _hourly,
      places: places,
      from: day,
      to: day,
    );
    return rows.map(_weather).toList(growable: false);
  }

  /// Wind speed 100 m up in metres per second, as it was forecast 24 to 29
  /// hours before each hour. The days, places and calls are as above.
  Future<List<List<double?>>> fetchDayAheadWind({
    required List<LatLng> places,
    required DateTime from,
    required DateTime to,
  }) async {
    const speed = 'wind_speed_100m_previous_day1';
    final rows = await _rows(
      host: 'previous-runs-api.open-meteo.com',
      hourly: speed,
      places: places,
      from: from,
      to: to,
    );
    return [
      for (final row in rows)
        if (row case {'hourly': {speed: final List<Object?> speeds}})
          _numbers(speeds)
        else
          throw const FormatException('Open-Meteo response has no past wind.'),
    ];
  }

  Future<List<Object?>> _rows({
    required String host,
    required String hourly,
    required List<LatLng> places,
    required DateTime from,
    required DateTime to,
    String path = '/v1/forecast',
    String model = 'ecmwf_ifs',
  }) async {
    final body = await _json.get(
      Uri.https(host, path, {
        'latitude': places.map((place) => place.latitude).join(','),
        'longitude': places.map((place) => place.longitude).join(','),
        'hourly': hourly,
        'models': model,
        'start_date': _date(from),
        'end_date': _date(to),
        'wind_speed_unit': 'ms',
        // The default prefers land, which is wrong for wind farms at sea.
        'cell_selection': 'nearest',
      }),
    );
    if (body case final List<Object?> rows when rows.length == places.length) {
      return rows;
    }
    throw const FormatException('Open-Meteo did not answer for every place.');
  }

  HourlyWeather _weather(Object? row) {
    if (row case {
      'hourly': {
        'wind_speed_100m': final List<Object?> speeds,
        'wind_direction_100m': final List<Object?> directions,
        'pressure_msl': final List<Object?> pressures,
      },
    }) {
      return (
        windSpeed: _numbers(speeds),
        windFrom: _numbers(directions),
        pressure: _numbers(pressures),
      );
    }
    throw const FormatException('Open-Meteo response has no hourly weather.');
  }

  List<double?> _numbers(List<Object?> values) => [
    for (final value in values) value is num ? value.toDouble() : null,
  ];

  String _date(DateTime day) => day.toIso8601String().substring(0, 10);
}
