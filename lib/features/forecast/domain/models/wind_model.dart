import '../../../grid_map/domain/models/wind_farm.dart';

/// How far a forecast was from what the wind could have generated, in
/// megawatts. The bias is above zero when the forecast was too high.
typedef Score = ({double error, double bias});

/// Wind speed in metres per second at every wind farm, in the order of the
/// farms. An hour with any farm missing is absent.
typedef FarmSpeeds = Map<DateTime, List<double>>;

/// What was learned for one week, from everything up to two days before it.
///
/// Each curve holds output at the model's wind speeds, as a share of capacity.
/// It can be above one, because the farms on the map also stand in for smaller
/// ones. [share] is how much of the farms still being built was running.
typedef WeekModel = ({
  DateTime from,
  double share,
  List<double> sea,
  List<double> land,
});

/// The score over days that the model had not seen.
typedef ModelTest = ({
  DateTime from,
  DateTime to,
  Score official,
  Score ours,

  /// Guessing that each hour will be the same as a day earlier.
  Score yesterday,

  /// Our average error minus the official one would fall in this range 95% of
  /// the time.
  ({double low, double high}) gap,
});

/// Power curves that turn wind at each farm into megawatts.
///
/// `research/wind_forecast.py` learns and tests them. [forecast] has to do the
/// same sums as `predict` there.
class WindModel {
  const WindModel({
    required this.speeds,
    required this.nearby,
    required this.unfinished,
    required this.weeks,
    required this.test,
    required this.units,
  });

  /// The curves are straight between these wind speeds, in metres per second.
  final List<double> speeds;

  /// Each forecast averages this many hours on either side.
  final int nearby;

  /// IDs of the farms that were being built.
  final Set<String> unfinished;

  /// In time order.
  final List<WeekModel> weeks;
  final ModelTest test;

  /// Elexon's codes for every wind farm that reports to it.
  final List<String> units;

  WeekModel get newest => weeks.last;

  /// What the wind could generate around [hour], in megawatts. Null when the
  /// wind for that hour, or a model for its week, is missing.
  double? forecast(DateTime hour, FarmSpeeds wind, List<WindFarm> farms) {
    final week = weeks.where((week) => !week.from.isAfter(hour)).lastOrNull;
    if (week == null || !wind.containsKey(hour)) return null;
    final near = [
      for (var step = -nearby; step <= nearby; step++)
        ?wind[hour.add(Duration(hours: step))],
    ];
    var total = 0.0;
    for (final atFarms in near) {
      for (final (index, farm) in farms.indexed) {
        final output = _output(
          atFarms[index],
          farm.offshore ? week.sea : week.land,
        );
        final running = unfinished.contains(farm.id) ? week.share : 1;
        total += farm.capacity * running * output;
      }
    }
    return total / near.length;
  }

  double _output(double speed, List<double> curve) {
    if (speed >= speeds.last) return curve.last;
    final above = speeds.indexWhere((knot) => knot > speed);
    final low = speeds[above - 1];
    final part = (speed - low) / (speeds[above] - low);
    return curve[above - 1] + part * (curve[above] - curve[above - 1]);
  }
}
