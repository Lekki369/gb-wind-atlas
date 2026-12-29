import 'package:equatable/equatable.dart';

import '../../../../core/domain/uk_time.dart';
import '../../../grid_map/domain/models/wind_farm.dart';
import '../../../overview/domain/models/generation_history.dart';
import 'official_forecast.dart';
import 'turned_down.dart';
import 'wind_model.dart';

/// Wind around one hour, in megawatts. Each value covers the half hour before
/// [time] and the one after. Anything unknown is null.
class ForecastHour extends Equatable {
  const ForecastHour({
    required this.time,
    this.generated,
    this.turnedDown,
    this.official,
    this.ours,
  });

  final DateTime time;
  final double? generated;
  final double? turnedDown;
  final double? official;
  final double? ours;

  /// What the wind could have generated. Both forecasts are for this.
  double? get possible => switch ((generated, turnedDown)) {
    (final generated?, final turnedDown?) => generated + turnedDown,
    _ => null,
  };

  @override
  List<Object?> get props => [time, generated, turnedDown, official, ours];
}

/// Both forecasts beside what happened, from seven days ago to the end of
/// tomorrow.
class WindForecast {
  const WindForecast({
    required this.start,
    required this.finish,
    required this.through,
    required this.hours,
  });

  /// Up to the newest reading, the forecasts are the ones made a day ahead.
  /// After it, they are the newest ones.
  factory WindForecast.compare({
    required GenerationHistory history,
    required List<WindFarm> farms,
    WindModel? model,
    OfficialForecast? official,
    TurnedDown? turnedDown,
    FarmSpeeds dayAheadWind = const {},
    FarmSpeeds newestWind = const {},
  }) {
    final start = history.snapshots.first.start;
    final through = history.latest.end;
    final finish = ukMidnight(toUkTime(through).add(const Duration(days: 2)));
    final generated = {
      for (final snapshot in history.snapshots) snapshot.start: snapshot.wind,
    };
    final first = start.minute == 0
        ? start
        : start.add(const Duration(minutes: 30));
    return WindForecast(
      start: start,
      finish: finish,
      through: through,
      hours: [
        for (
          var time = first;
          time.isBefore(finish);
          time = time.add(const Duration(hours: 1))
        )
          if (time.isBefore(through))
            ForecastHour(
              time: time,
              generated: _around(time, (half) => generated[half]?.toDouble()),
              turnedDown: _around(time, (half) => turnedDown?.during(half)),
              official: official?.dayAhead[time]?.toDouble(),
              ours: model?.forecast(time, dayAheadWind, farms),
            )
          else
            ForecastHour(
              time: time,
              official: official?.newest[time]?.toDouble(),
              ours: model?.forecast(time, newestWind, farms),
            ),
      ],
    );
  }

  /// Midnight at each end, in UTC.
  final DateTime start;
  final DateTime finish;

  /// The end of the newest reading.
  final DateTime through;
  final List<ForecastHour> hours;

  /// Null until an hour has everything it needs. Both are scored on the same
  /// hours.
  ({Score official, Score ours, int hours})? get score {
    final official = <double>[];
    final ours = <double>[];
    for (final hour in hours) {
      if (hour case ForecastHour(
        possible: final possible?,
        official: final theirs?,
        ours: final own?,
      )) {
        official.add(theirs - possible);
        ours.add(own - possible);
      }
    }
    if (official.isEmpty) return null;
    return (
      official: _score(official),
      ours: _score(ours),
      hours: official.length,
    );
  }

  /// The UK day after the newest reading.
  List<ForecastHour> get tomorrow {
    final midnight = ukMidnight(toUkTime(through).add(const Duration(days: 1)));
    return [
      for (final hour in hours)
        if (!hour.time.isBefore(midnight)) hour,
    ];
  }

  static double? _around(DateTime time, double? Function(DateTime half) at) {
    final before = at(time.subtract(const Duration(minutes: 30)));
    final after = at(time);
    return before == null || after == null ? null : (before + after) / 2;
  }

  static Score _score(List<double> differences) => (
    error: _mean(differences.map((difference) => difference.abs())),
    bias: _mean(differences),
  );

  static double _mean(Iterable<double> values) =>
      values.fold(0.0, (sum, value) => sum + value) / values.length;
}
