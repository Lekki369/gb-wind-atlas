import 'dart:convert';
import 'dart:typed_data';

import 'package:fpdart/fpdart.dart';

import '../../../core/domain/failures/failure.dart';
import '../../../core/domain/uk_time.dart';
import '../../../core/infrastructure/bundled_files.dart';
import '../../../core/infrastructure/copies.dart';
import '../../../core/infrastructure/elexon_service.dart';
import '../../../core/infrastructure/open_meteo_service.dart';
import '../../grid_map/domain/models/wind_farm.dart';
import '../domain/models/official_forecast.dart';
import '../domain/models/turned_down.dart';
import '../domain/models/wind_model.dart';

/// Wind made a day ahead, with the farms it is for.
typedef _PastWind = ({DateTime fetchedAt, String farms, FarmSpeeds speeds});

/// What the forecast page needs besides output and the newest weather.
final class ForecastRepository {
  const ForecastRepository({
    required this.bundled,
    required this.copies,
    required this.elexon,
    required this.openMeteo,
    required this.now,
  });

  static const _reuseFor = Duration(minutes: 30);

  final BundledFiles bundled;
  final Copies copies;
  final ElexonService elexon;
  final OpenMeteoService openMeteo;
  final DateTime Function() now;

  /// The published model, or the bundled one when it cannot be read.
  Future<WindModel> model() async {
    if (await copies.published.read('wind_model') case final published?) {
      try {
        return _model(published);
      } on FormatException {
        // The page shows how old the bundled model is.
      }
    }
    return _model(await bundled.read('wind_model'));
  }

  /// The official forecast for every hour after [from].
  Future<Either<Failure, OfficialForecast>> official(DateTime from) =>
      copies.load(
        name: 'forecast.official',
        decode: _decodeOfficial,
        encode: _encodeOfficial,
        fetchedAt: (saved) => saved.fetchedAt,
        isFresh: (saved) => _isNew(saved.fetchedAt),
        fetch: (_) => _fetchOfficial(from),
      );

  /// The wind at [farms] for every hour after [from], as forecast a day ahead.
  Future<Either<Failure, FarmSpeeds>> dayAheadWind(
    List<WindFarm> farms,
    DateTime from,
  ) async {
    final ids = farms.map((farm) => farm.id).join(' ');
    final result = await copies.load(
      name: 'forecast.day_ahead_wind',
      decode: _decodeWind,
      encode: _encodeWind,
      fetchedAt: (saved) => saved.fetchedAt,
      isFresh: (saved) {
        final time = now();
        final soon = DateTime.utc(
          time.year,
          time.month,
          time.day,
          time.hour + 3,
        );
        return saved.farms == ids &&
            (saved.speeds.containsKey(soon) || _isNew(saved.fetchedAt));
      },
      fetch: (_) => _fetchWind(farms, ids, from),
    );
    return result.map((wind) => wind.farms == ids ? wind.speeds : const {});
  }

  /// What the grid told [units] to turn down since [from].
  Future<Either<Failure, TurnedDown>> turnedDown(
    List<String> units,
    DateTime from,
  ) => copies.load(
    name: 'forecast.turned_down',
    decode: _decodeTurnedDown,
    encode: _encodeTurnedDown,
    fetchedAt: (saved) => saved.fetchedAt,
    isFresh: (saved) => _isNew(saved.fetchedAt),
    fetch: (saved) => _fetchTurnedDown(saved, units, from),
  );

  bool _isNew(DateTime fetchedAt) => now().difference(fetchedAt) < _reuseFor;

  Future<OfficialForecast> _fetchOfficial(DateTime from) async {
    final fetchedAt = now();
    final rows = await elexon.fetchWindForecasts(
      // One is published at least every four hours.
      from: dayAheadDeadline(from).subtract(const Duration(hours: 5)),
      to: fetchedAt,
    );
    if (rows.isEmpty) {
      throw const FormatException('No official forecast was published.');
    }
    final dayAhead = <DateTime, int>{};
    final newest = <DateTime, int>{};
    rows.sort((a, b) => a.published.compareTo(b.published));
    for (final (:published, :hour, :megawatts) in rows) {
      if (hour.isBefore(from)) continue;
      newest[hour] = megawatts;
      if (!published.isAfter(dayAheadDeadline(hour))) {
        dayAhead[hour] = megawatts;
      }
    }
    return OfficialForecast(
      fetchedAt: fetchedAt,
      dayAhead: dayAhead,
      newest: newest,
    );
  }

  Future<_PastWind> _fetchWind(
    List<WindFarm> farms,
    String ids,
    DateTime from,
  ) async {
    final fetchedAt = now();
    // The first forecast also averages the hours just before it.
    final first = from.subtract(const Duration(hours: 3));
    final day = DateTime.utc(first.year, first.month, first.day);
    final places = await openMeteo.fetchDayAheadWind(
      places: [for (final farm in farms) farm.position],
      from: day,
      to: fetchedAt.add(const Duration(days: 1)),
    );
    final speeds = <DateTime, List<double>>{};
    for (var hour = 0; hour < places.first.length; hour++) {
      final time = day.add(Duration(hours: hour));
      if (dayAheadDeadline(time).isAfter(fetchedAt)) break;
      final atFarms = [for (final place in places) ?place[hour]];
      if (atFarms.length == farms.length) speeds[time] = atFarms;
    }
    if (speeds.isEmpty) throw const FormatException('No past wind.');
    return (fetchedAt: fetchedAt, farms: ids, speeds: speeds);
  }

  /// Loads the days that [saved] is missing, and the newest one again.
  Future<TurnedDown> _fetchTurnedDown(
    TurnedDown? saved,
    List<String> units,
    DateTime from,
  ) async {
    final fetchedAt = now();
    final known = saved != null && !saved.from.isAfter(from) ? saved : null;
    final first = toUkTime(
      known != null && known.through.isAfter(from) ? known.through : from,
    );
    final last = toUkTime(fetchedAt);
    final days = await Future.wait([
      for (
        var day = DateTime.utc(first.year, first.month, first.day);
        !day.isAfter(last);
        day = day.add(const Duration(days: 1))
      )
        elexon.fetchTurnedDown(day: day, units: units),
    ]);
    final loaded = {for (final day in days) ...day};
    // An instruction appears about 20 minutes after its half hour ends. Until
    // then, nothing reported does not mean that nothing was turned down.
    final settled = fetchedAt.subtract(const Duration(minutes: 45));
    final through = loaded.keys
        .map((start) => start.add(const Duration(minutes: 30)))
        .followedBy([_halfHour(settled)])
        .reduce((a, b) => a.isAfter(b) ? a : b);
    return TurnedDown(
      fetchedAt: fetchedAt,
      from: from,
      through: through,
      megawatts: {
        for (final MapEntry(key: start, value: megawatts) in {
          ...?known?.megawatts,
          ...loaded,
        }.entries)
          if (!start.isBefore(from)) start: megawatts,
      },
    );
  }

  static DateTime _halfHour(DateTime time) => DateTime.utc(
    time.year,
    time.month,
    time.day,
    time.hour,
    time.minute ~/ 30 * 30,
  );

  static WindModel _model(Object? body) {
    if (body
        case {
          'knots': final List<Object?> speeds,
          'nearby': final int nearby,
          'new': final List<Object?> unfinished,
          'models': final List<Object?> weeks,
          'test': {
            'from': final String from,
            'to': final String to,
            'official': final Object official,
            'ours': final Object ours,
            'yesterday': final Object yesterday,
            'oursMinusOfficial': [final num low, final num high],
          },
          'units': final List<Object?> units,
        }
        when weeks.isNotEmpty) {
      return WindModel(
        speeds: _numbers(speeds),
        nearby: nearby,
        unfinished: unfinished.cast<String>().toSet(),
        weeks: weeks.map(_week).toList(growable: false),
        test: (
          from: DateTime.parse('${from}T00:00Z'),
          to: DateTime.parse('${to}T00:00Z'),
          official: _score(official),
          ours: _score(ours),
          yesterday: _score(yesterday),
          gap: (low: low.toDouble(), high: high.toDouble()),
        ),
        units: units.cast<String>(),
      );
    }
    throw const FormatException('Invalid wind model.');
  }

  static WeekModel _week(Object? row) {
    if (row case {
      'from': final String from,
      'share': final num share,
      'sea': final List<Object?> sea,
      'land': final List<Object?> land,
    }) {
      return (
        from: DateTime.parse('${from}T00:00Z'),
        share: share.toDouble(),
        sea: _numbers(sea),
        land: _numbers(land),
      );
    }
    throw const FormatException('Invalid week in the wind model.');
  }

  static Score _score(Object row) {
    if (row case {'error': final num error, 'bias': final num bias}) {
      return (error: error.toDouble(), bias: bias.toDouble());
    }
    throw const FormatException('Invalid score in the wind model.');
  }

  static List<double> _numbers(List<Object?> values) => [
    for (final value in values)
      if (value is num)
        value.toDouble()
      else
        throw const FormatException('Invalid number in the wind model.'),
  ];

  static Object _encodeOfficial(OfficialForecast forecast) => {
    'fetchedAt': forecast.fetchedAt.toIso8601String(),
    'dayAhead': _encodeTimes(forecast.dayAhead),
    'newest': _encodeTimes(forecast.newest),
  };

  static OfficialForecast _decodeOfficial(Object? body) {
    if (body case {
      'fetchedAt': final String fetchedAt,
      'dayAhead': final Map<String, Object?> dayAhead,
      'newest': final Map<String, Object?> newest,
    }) {
      return OfficialForecast(
        fetchedAt: DateTime.parse(fetchedAt),
        dayAhead: _decodeTimes<int>(dayAhead),
        newest: _decodeTimes<int>(newest),
      );
    }
    throw const FormatException('Invalid saved forecast.');
  }

  static Object _encodeTurnedDown(TurnedDown value) => {
    'fetchedAt': value.fetchedAt.toIso8601String(),
    'from': value.from.toIso8601String(),
    'through': value.through.toIso8601String(),
    'megawatts': _encodeTimes(value.megawatts),
  };

  static TurnedDown _decodeTurnedDown(Object? body) {
    if (body case {
      'fetchedAt': final String fetchedAt,
      'from': final String from,
      'through': final String through,
      'megawatts': final Map<String, Object?> megawatts,
    }) {
      return TurnedDown(
        fetchedAt: DateTime.parse(fetchedAt),
        from: DateTime.parse(from),
        through: DateTime.parse(through),
        megawatts: _decodeTimes<num>(megawatts)
            .map((start, value) => MapEntry(start, value.toDouble())),
      );
    }
    throw const FormatException('Invalid saved turned-down power.');
  }

  /// Speeds in cm/s, which holds every digit that Open-Meteo sends.
  static Object _encodeWind(_PastWind wind) => {
    'fetchedAt': wind.fetchedAt.toIso8601String(),
    'farms': wind.farms,
    'hours': [for (final hour in wind.speeds.keys) hour.toIso8601String()],
    'speeds': base64Encode(
      Uint8List.sublistView(
        Int16List.fromList([
          for (final atFarms in wind.speeds.values)
            for (final speed in atFarms) (speed * 100).round(),
        ]),
      ),
    ),
  };

  static _PastWind _decodeWind(Object? body) {
    if (body case {
      'fetchedAt': final String fetchedAt,
      'farms': final String farms,
      'hours': final List<Object?> hours,
      'speeds': final String speeds,
    }) {
      final values = Int16List.sublistView(base64Decode(speeds));
      final count = farms.split(' ').length;
      return (
        fetchedAt: DateTime.parse(fetchedAt),
        farms: farms,
        speeds: {
          for (final (index, hour) in hours.cast<String>().indexed)
            DateTime.parse(hour): [
              for (var farm = 0; farm < count; farm++)
                values[index * count + farm] / 100,
            ],
        },
      );
    }
    throw const FormatException('Invalid saved wind.');
  }

  static Map<String, num> _encodeTimes(Map<DateTime, num> values) => {
    for (final MapEntry(key: time, :value) in values.entries)
      time.toIso8601String(): value,
  };

  static Map<DateTime, T> _decodeTimes<T extends num>(
    Map<String, Object?> values,
  ) => {
    for (final MapEntry(key: time, :value) in values.entries)
      if (value is T) DateTime.parse(time): value,
  };
}
