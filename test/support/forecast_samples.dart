import 'dart:convert';

import 'package:gb_wind_atlas/features/forecast/domain/models/wind_model.dart';
import 'package:http/http.dart' as http;

/// Output rises evenly to full power at 20 m/s, at sea and on land.
WindModel sampleModel({
  Set<String> unfinished = const {},
  double share = 1,
  int nearby = 0,
  Score official = (error: 800, bias: -200),
  Score ours = (error: 750, bias: -100),
  ({double low, double high}) gap = (low: -160, high: 20),
}) => WindModel(
  speeds: const [0, 20],
  nearby: nearby,
  unfinished: unfinished,
  weeks: [
    (from: DateTime.utc(2026, 12, 14), share: share, sea: [0, 1], land: [0, 1]),
  ],
  test: (
    from: DateTime.utc(2026, 9),
    to: DateTime.utc(2026, 12, 27),
    official: official,
    ours: ours,
    yesterday: (error: 5500, bias: 0),
    gap: gap,
  ),
  units: const ['T_ONE-1', 'T_TWO-1'],
);

const _issueTimes = [
  (2, 30),
  (4, 30),
  (7, 30),
  (9, 30),
  (11, 30),
  (15, 30),
  (18, 30),
  (22, 30),
];

/// Elexon's answer to [request] for the official forecast. Like the real ones,
/// each covers 21:00 on the day before to 21:00 two days later.
http.Response sampleOfficial(
  http.Request request,
  int Function(DateTime published, DateTime hour) megawatts,
) {
  final query = request.url.queryParameters;
  final from = DateTime.parse(query['publishDateTimeFrom']!);
  final to = DateTime.parse(query['publishDateTimeTo']!);
  return http.Response(
    jsonEncode([
      for (
        var day = from.day;
        day <= from.day + to.difference(from).inDays + 1;
        day++
      )
        for (final (hour, minute) in _issueTimes)
          if (DateTime.utc(from.year, from.month, day, hour, minute)
              case final published
              when !published.isBefore(from) && !published.isAfter(to))
            for (var step = 0; step <= 72; step++)
              if (DateTime.utc(from.year, from.month, day - 1, 21 + step)
                  case final hour)
                {
                  'publishTime': published.toIso8601String(),
                  'startTime': hour.toIso8601String(),
                  'generation': megawatts(published, hour),
                },
    ]),
    200,
  );
}

/// Open-Meteo's answer to [request] for wind that was forecast a day ahead.
http.Response sampleDayAheadWind(
  http.Request request,
  num? Function(int place, DateTime hour) speed,
) {
  final query = request.url.queryParameters;
  final first = DateTime.parse('${query['start_date']}T00:00:00Z');
  final last = DateTime.parse('${query['end_date']}T23:00:00Z');
  final hours = last.difference(first).inHours + 1;
  return http.Response(
    jsonEncode([
      for (var place = 0; place < query['latitude']!.split(',').length; place++)
        {
          'hourly': {
            'wind_speed_100m_previous_day1': [
              for (var hour = 0; hour < hours; hour++)
                speed(place, first.add(Duration(hours: hour))),
            ],
          },
        },
    ]),
    200,
  );
}
