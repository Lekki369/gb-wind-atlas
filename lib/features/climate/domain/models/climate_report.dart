typedef DatedValue = ({DateTime date, double value});

/// How the strength of an El Niño is measured from sea temperature.
enum OceanIndex {
  relative('Relative'),
  traditional('Traditional');

  const OceanIndex(this.label);

  final String label;
}

/// NOAA's El Niño and North Atlantic Oscillation (NAO) readings.
class ClimateReport {
  const ClimateReport({
    required this.weekly,
    required this.events,
    required this.naoDaily,
  });

  /// Weekly Niño 3.4 sea temperature, in °C above the 1991 to 2020 average.
  final List<DatedValue> weekly;

  /// Three-month averages for each index, keyed by the year the event began.
  /// Every list starts with December to February of that year.
  final Map<OceanIndex, Map<int, List<double>>> events;

  final List<DatedValue> naoDaily;

  int get currentEvent => events[OceanIndex.relative]!.keys.last;

  /// The mean of up to 30 recent days, which is steadier than a single day.
  double get recentNao {
    final days = naoDaily.length > 30
        ? naoDaily.sublist(naoDaily.length - 30)
        : naoDaily;
    return days.fold(0.0, (sum, day) => sum + day.value) / days.length;
  }
}
