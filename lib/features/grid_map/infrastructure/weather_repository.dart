import 'dart:convert';
import 'dart:typed_data';

import 'package:fpdart/fpdart.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/domain/failures/failure.dart';
import '../../../core/infrastructure/copies.dart';
import '../../../core/infrastructure/open_meteo_service.dart';
import '../domain/models/weather_grid.dart';
import '../domain/models/weather_history.dart';
import '../domain/models/wind.dart';
import '../domain/models/wind_farm.dart';

/// Whole numbers for each place, hour by hour: wind speed in cm/s, wind
/// direction in degrees and pressure in tenths of a hPa. This holds every digit
/// that Open-Meteo sends in a quarter of the space.
typedef _Table = ({DateTime fetchedAt, DateTime from, Int16List values});

final class WeatherRepository {
  WeatherRepository({
    required this.service,
    required this.copies,
    required this.now,
  });

  /// The model runs every six hours, and each download uses one call for every
  /// place.
  static const _reuseFor = Duration(hours: 3);
  static const _missing = -32768;

  final OpenMeteoService service;
  final Copies copies;
  final DateTime Function() now;

  /// Kept because unpacking a copy is slow.
  WeatherHistory? _known;

  /// Weather for the replay and the rest of tomorrow, or a copy when Open-Meteo
  /// cannot be reached.
  Future<Either<Failure, WeatherHistory>> latest(List<WindFarm> farms) async {
    final known = _known;
    if (known != null && _isFresh(known.fetchedAt)) return Right(known);
    final result = await copies.load(
      name: 'grid_map.weather',
      decode: (json) => _decode(json, farms),
      encode: (table) => _encode(table, farms),
      fetchedAt: (table) => table.fetchedAt,
      isFresh: (table) => _isFresh(table.fetchedAt),
      fetch: (_) => _fetch(farms),
    );
    return result.map(
      (table) => known != null && table.fetchedAt == known.fetchedAt
          ? known
          : _known = _history(table, farms),
    );
  }

  bool _isFresh(DateTime fetchedAt) => now().difference(fetchedAt) < _reuseFor;

  Future<_Table> _fetch(List<WindFarm> farms) async {
    final fetchedAt = now();
    final today = DateTime.utc(fetchedAt.year, fetchedAt.month, fetchedAt.day);
    // The replay starts seven days ago, at midnight in the UK. In summer that is
    // still the day before in UTC.
    final from = today.subtract(const Duration(days: 8));
    final places = await service.fetchHourly(
      places: _places(farms),
      from: from,
      to: today.add(const Duration(days: 1)),
    );
    final hours = places.first.pressure.length;
    return (
      fetchedAt: fetchedAt,
      from: from,
      values: Int16List.fromList([
        for (var hour = 0; hour < hours; hour++)
          for (final place in places) ...[
            _pack(place.windSpeed[hour], 100),
            _pack(place.windFrom[hour], 1),
            _pack(place.pressure[hour], 10),
          ],
      ]),
    );
  }

  static int _pack(double? value, int scale) =>
      value == null ? _missing : (value * scale).round();

  static final _points = GridShape.live.points;

  static List<LatLng> _places(List<WindFarm> farms) => [
    ..._points,
    for (final farm in farms) farm.position,
  ];

  WeatherHistory _history(_Table table, List<WindFarm> farms) {
    final hourLength = (_points.length + farms.length) * 3;
    return WeatherHistory(
      fetchedAt: table.fetchedAt,
      hours: {
        for (var hour = 0; hour < table.values.length ~/ hourLength; hour++)
          table.from.add(Duration(hours: hour)): _hour(
            Int16List.sublistView(
              table.values,
              hour * hourLength,
              (hour + 1) * hourLength,
            ),
            farms,
          ),
      },
    );
  }

  WeatherHour _hour(Int16List values, List<WindFarm> farms) {
    Wind? wind(int place) =>
        switch ((values[place * 3], values[place * 3 + 1])) {
          (_missing, _) || (_, _missing) => null,
          (final speed, final from) => Wind(
            speed: speed / 100,
            from: from.toDouble(),
          ),
        };
    final count = _points.length;
    final winds = [for (var i = 0; i < count; i++) ?wind(i)];
    final pressures = [
      for (var i = 0; i < count; i++)
        if (values[i * 3 + 2] case final pressure when pressure != _missing)
          pressure / 10,
    ];
    return WeatherHour(
      grid: winds.length == count && pressures.length == count
          ? WeatherGrid(winds: winds, pressures: pressures)
          : null,
      farmWinds: {
        for (final (index, farm) in farms.indexed)
          farm.id: ?wind(count + index),
      },
    );
  }

  static Object _encode(_Table table, List<WindFarm> farms) => {
    'fetchedAt': table.fetchedAt.toIso8601String(),
    'from': table.from.toIso8601String(),
    'places': _describe(farms),
    'values': base64Encode(Uint8List.sublistView(table.values)),
  };

  static _Table _decode(Object? body, List<WindFarm> farms) {
    if (body
        case {
          'fetchedAt': final String fetchedAt,
          'from': final String from,
          'places': final String places,
          'values': final String values,
        }
        when places == _describe(farms)) {
      return (
        fetchedAt: DateTime.parse(fetchedAt),
        from: DateTime.parse(from),
        values: Int16List.sublistView(base64Decode(values)),
      );
    }
    throw const FormatException('Saved weather is for other places.');
  }

  /// With fixed decimals, because Dart writes -20.0 as -20 in a browser but not
  /// in the tool that makes the published copy.
  static String _describe(List<WindFarm> farms) => [
    for (final LatLng(:latitude, :longitude) in _places(farms))
      '${latitude.toStringAsFixed(3)},${longitude.toStringAsFixed(3)}',
  ].join(' ');
}
