import 'weather_grid.dart';
import 'wind.dart';

/// Wind 100 m up and sea-level pressure at one moment.
class WeatherHour {
  const WeatherHour({required this.grid, required this.farmWinds});

  /// Null when the model left out any point.
  final WeatherGrid? grid;

  /// By wind farm ID. A farm that the model left out is absent.
  final Map<String, Wind> farmWinds;
}

/// Weather for every hour of the replay.
class WeatherHistory {
  const WeatherHistory({required this.fetchedAt, required this.hours});

  final DateTime fetchedAt;
  final Map<DateTime, WeatherHour> hours;

  /// The weather for the half hour from [start]. The model gives the weather on
  /// each hour, which stands for the half hour before it and the one after.
  WeatherHour? during(DateTime start) =>
      hours[start.minute < 30 ? start : start.add(const Duration(minutes: 30))];
}
