import 'dart:convert';

import 'package:http/http.dart' as http;

/// Open-Meteo's answer to [request], with values from [weather] for each place
/// and hour.
http.Response sampleWeather(
  http.Request request,
  ({num? speed, num? from, num? pressure}) Function(int place, DateTime hour)
  weather,
) {
  final query = request.url.queryParameters;
  final first = DateTime.parse('${query['start_date']}T00:00:00Z');
  final last = DateTime.parse('${query['end_date']}T23:00:00Z');
  final hours = [
    for (
      var hour = first;
      !hour.isAfter(last);
      hour = hour.add(const Duration(hours: 1))
    )
      hour,
  ];
  return http.Response(
    jsonEncode([
      for (var i = 0; i < query['latitude']!.split(',').length; i++)
        {
          'hourly': {
            'wind_speed_100m': [for (final h in hours) weather(i, h).speed],
            'wind_direction_100m': [for (final h in hours) weather(i, h).from],
            'pressure_msl': [for (final h in hours) weather(i, h).pressure],
          },
        },
    ]),
    200,
  );
}
