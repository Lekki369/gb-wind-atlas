/// The grid operator's wind forecast, in megawatts for each hour.
class OfficialForecast {
  const OfficialForecast({
    required this.fetchedAt,
    required this.dayAhead,
    required this.newest,
  });

  final DateTime fetchedAt;

  /// The last one published by [dayAheadDeadline].
  final Map<DateTime, int> dayAhead;
  final Map<DateTime, int> newest;
}

/// When the weather behind our day-ahead forecast for [hour] comes out.
///
/// The weather model starts every six hours, and a run is out within seven. Our
/// forecast uses the run that started 24 to 29 hours before the hour. The
/// official forecast has to be out by the same time for a fair comparison.
DateTime dayAheadDeadline(DateTime hour) =>
    DateTime.utc(hour.year, hour.month, hour.day - 1, hour.hour ~/ 6 * 6 + 7);
