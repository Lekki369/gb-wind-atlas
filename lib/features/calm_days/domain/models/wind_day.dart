import 'weather_type.dart';

/// The wind farms that a day is judged with.
enum Fleet {
  then('What happened'),
  today('Today’s wind farms');

  const Fleet(this.label);

  final String label;
}

/// How much of the electricity came from the wind.
enum WindLevel {
  calm,
  low,
  medium,
  high;

  /// There is no official limit for a calm day. This one, and the one for a dark
  /// day, are from StromNetz Live.
  static const calmBelow = 0.12;

  static WindLevel of(double share) => switch (share) {
    < calmBelow => calm,
    < 0.3 => low,
    < 0.5 => medium,
    _ => high,
  };
}

/// One day in the UK. Power is the day's average, in megawatts.
class WindDay {
  const WindDay({
    required this.date,
    required this.wind,
    required this.solar,
    required this.supply,
    required this.windToday,
    required this.supplyToday,
    required this.windSpeed,
    required this.weather,
  });

  static const _darkBelow = 0.08;

  /// Midnight UTC in every season, so that days can be counted.
  final DateTime date;

  final int? wind;
  final int? solar;

  /// Everything together, imports included.
  final int? supply;

  /// What today's wind farms would have made in this day's weather.
  final int? windToday;

  /// What Britain uses now in the same month.
  final int supplyToday;

  /// In metres per second, 100 m up at today's wind farms.
  final double? windSpeed;

  final WeatherType? weather;

  /// The part of the electricity that the wind made, from 0 to 1. Null while a
  /// number is missing.
  double? share(Fleet fleet) => switch (fleet) {
    Fleet.then => _part(wind, supply),
    Fleet.today => _part(windToday, supplyToday),
  };

  double? get solarShare => _part(solar, supply);

  WindLevel? level(Fleet fleet) => switch (share(fleet)) {
    null => null,
    final share => WindLevel.of(share),
  };

  bool isCalm(Fleet fleet) => level(fleet) == WindLevel.calm;

  /// Whether solar made little too.
  bool get isDark => switch (solarShare) {
    null => false,
    final share => share < _darkBelow,
  };

  static double? _part(int? part, int? whole) =>
      part == null || whole == null || whole == 0 ? null : part / whole;
}
