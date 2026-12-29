import 'package:gb_wind_atlas/features/calm_days/domain/models/calm_record.dart';
import 'package:gb_wind_atlas/features/calm_days/domain/models/weather_type.dart';
import 'package:gb_wind_atlas/features/calm_days/domain/models/wind_day.dart';

/// A day on which wind made [share] percent and solar [solar] percent of 40 GW.
/// Today's wind farms would have made [today] percent of the 30 GW used now.
WindDay sampleDay(
  DateTime date, {
  num? share = 40,
  num solar = 10,
  num? today = 50,
  double? speed = 9,
  WeatherType? weather = const WeatherType(wind: 'Westerly'),
}) => WindDay(
  date: date,
  wind: share == null ? null : (share * 400).round(),
  solar: share == null ? null : (solar * 400).round(),
  supply: share == null ? null : 40000,
  windToday: today == null ? null : (today * 300).round(),
  supplyToday: 30000,
  windSpeed: speed,
  weather: weather,
);

/// Windy days from 2016 up to [last], apart from the [special] ones.
CalmRecord sampleRecord(DateTime last, Iterable<WindDay> special) {
  final first = DateTime.utc(2016);
  final byDate = {for (final day in special) day.date: day};
  return CalmRecord(
    days: [
      for (
        var date = first;
        !date.isAfter(last);
        date = date.add(const Duration(days: 1))
      )
        byDate[date] ?? sampleDay(date),
    ],
    fleetMonth: DateTime(2026, 12),
    test: (
      days: 353,
      error: 511,
      average: 11810,
      calm: 28,
      found: 27,
      falseAlarms: 3,
    ),
  );
}
