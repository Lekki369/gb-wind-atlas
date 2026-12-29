import 'json_client.dart';

typedef FuelReading = ({DateTime start, String code, int megawatts});

/// Planned output moving evenly between two levels, in megawatts.
typedef PlannedLevel = ({
  String unit,
  DateTime from,
  DateTime to,
  num startLevel,
  num endLevel,
});

/// One hour of a wind forecast made by the grid operator, in megawatts.
typedef OfficialForecastHour = ({
  DateTime published,
  DateTime hour,
  int megawatts,
});

/// Elexon's public Insights API. It needs no key and allows browser calls.
final class ElexonService {
  const ElexonService(this._json);

  final JsonClient _json;

  /// Generation and interconnector flow for UK settlement dates [from] to [to].
  Future<List<FuelReading>> fetchFuelHalfHourly({
    required DateTime from,
    required DateTime to,
  }) async {
    final rows = await _rows('datasets/FUELHH', _settlementDates(from, to));
    return [
      for (final row in rows)
        if (row case {
          'startTime': final String start,
          'fuelType': final String code,
          'generation': final int megawatts,
        })
          if (DateTime.tryParse(start) case final time?)
            (start: time.toUtc(), code: code, megawatts: megawatts),
    ];
  }

  /// Initial demand outturn in megawatts, by half-hour start.
  Future<Map<DateTime, int>> fetchDemand({
    required DateTime from,
    required DateTime to,
  }) async {
    final rows = await _rows('demand/outturn', _settlementDates(from, to));
    return {
      for (final row in rows)
        if (row
            case {
              'startTime': final String start,
              'initialDemandOutturn': final int megawatts,
            }
            when megawatts > 0)
          if (DateTime.tryParse(start) case final time?)
            time.toUtc(): megawatts,
    };
  }

  /// The market index price in pounds per MWh, by half-hour start.
  ///
  /// Elexon writes a price and volume of zero when too little was traded to set
  /// a price, so those half hours are left out.
  Future<Map<DateTime, double>> fetchMarketPrices({
    required DateTime from,
    required DateTime to,
  }) async {
    final rows = await _stream('datasets/MID/stream', {
      'from': _time(from),
      'to': _time(to),
      'dataProviders': 'APXMIDP',
    });
    return {
      for (final row in rows)
        if (row
            case {
              'dataProvider': 'APXMIDP',
              'startTime': final String start,
              'price': final num price,
              'volume': final num volume,
            }
            when volume > 0)
          if (DateTime.tryParse(start) case final time?)
            time.toUtc(): price.toDouble(),
    };
  }

  /// What each unit told the grid it plans to generate (physical notifications).
  Future<List<PlannedLevel>> fetchPlannedOutput({
    required List<String> units,
    required DateTime from,
    required DateTime to,
  }) async {
    final rows = await _stream('datasets/PN/stream', {
      'from': _time(from),
      'to': _time(to),
      'bmUnit': units,
    });
    return [
      for (final row in rows)
        if (row case {
          'bmUnit': final String unit,
          'timeFrom': final String from,
          'timeTo': final String to,
          'levelFrom': final num startLevel,
          'levelTo': final num endLevel,
        })
          (
            unit: unit,
            from: DateTime.parse(from),
            to: DateTime.parse(to),
            startLevel: startLevel,
            endLevel: endLevel,
          ),
    ];
  }

  /// Every hour of every official wind forecast published from [from] to [to].
  /// A new one comes out eight times a day and covers about two days.
  Future<List<OfficialForecastHour>> fetchWindForecasts({
    required DateTime from,
    required DateTime to,
  }) async {
    final rows = await _stream('datasets/WINDFOR/stream', {
      'publishDateTimeFrom': _time(from),
      'publishDateTimeTo': _time(to),
    });
    return [
      for (final row in rows)
        if (row case {
          'publishTime': final String published,
          'startTime': final String hour,
          'generation': final int megawatts,
        })
          (
            published: DateTime.parse(published),
            hour: DateTime.parse(hour),
            megawatts: megawatts,
          ),
    ];
  }

  /// How far the grid told [units] to turn down on the UK date [day], in
  /// megawatts by half-hour start. Half hours without an instruction are absent.
  Future<Map<DateTime, double>> fetchTurnedDown({
    required DateTime day,
    required List<String> units,
  }) async {
    final rows = await _rows(
      'balancing/settlement/acceptance/volumes/all/bid/${_date(day)}',
      {'bmUnit': units},
    );
    final megawatts = <DateTime, double>{};
    for (final row in rows) {
      if (row case {
        'startTime': final String start,
        'totalVolumeAccepted': final num volume,
      }) {
        // The volume is in MWh over half an hour, and below zero.
        megawatts.update(
          DateTime.parse(start),
          (total) => total - 2 * volume,
          ifAbsent: () => -2.0 * volume,
        );
      }
    }
    return megawatts;
  }

  Future<List<Object?>> _stream(String path, Map<String, Object> query) async {
    final body = await _get(path, query);
    if (body is List<Object?>) return body;
    throw const FormatException('Elexon response is not a list.');
  }

  Future<List<Object?>> _rows(String path, Map<String, Object> query) async {
    final body = await _get(path, {...query, 'format': 'json'});
    if (body case {'data': final List<Object?> rows}) return rows;
    throw const FormatException('Elexon response has no data list.');
  }

  Future<Object?> _get(String path, Map<String, Object> query) =>
      _json.get(Uri.https('data.elexon.co.uk', '/bmrs/api/v1/$path', query));

  Map<String, String> _settlementDates(DateTime from, DateTime to) => {
    'settlementDateFrom': _date(from),
    'settlementDateTo': _date(to),
  };

  String _time(DateTime time) => time.toUtc().toIso8601String();

  String _date(DateTime day) => day.toIso8601String().substring(0, 10);
}
