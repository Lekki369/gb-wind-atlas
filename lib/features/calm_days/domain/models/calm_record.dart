import 'weather_type.dart';
import 'wind_day.dart';

/// Calm days in a row.
typedef CalmSpell = ({DateTime from, int days});

/// How well today's wind farms could be estimated, on days that the model had
/// not seen. Power is in megawatts.
typedef EstimateTest = ({
  int days,
  int error,
  int average,
  int calm,
  int found,
  int falseAlarms,
});

/// The days of one year, judged with one [fleet].
class CalmYear {
  CalmYear({required this.year, required this.fleet, required this.days});

  final int year;
  final Fleet fleet;
  final List<WindDay> days;

  late final List<WindDay> calmDays = [
    for (final day in days)
      if (day.isCalm(fleet)) day,
  ];

  /// Calm days on which solar made little too.
  int get dark => calmDays.where((day) => day.isDark).length;

  /// The first one, if two are as long. Null without a calm day.
  late final CalmSpell? longestSpell = () {
    CalmSpell? longest;
    CalmSpell? current;
    for (final day in calmDays) {
      current =
          current != null &&
              day.date.difference(current.from).inDays == current.days
          ? (from: current.from, days: current.days + 1)
          : (from: day.date, days: 1);
      if (current.days > (longest?.days ?? 0)) longest = current;
    }
    return longest;
  }();

  late final WindDay? calmest = () {
    WindDay? calmest;
    for (final day in days) {
      final share = day.share(fleet);
      if (share == null) continue;
      if (calmest == null || share < calmest.share(fleet)!) calmest = day;
    }
    return calmest;
  }();

  /// In metres per second, 100 m up at today's wind farms.
  double get averageWindSpeed {
    final speeds = [for (final day in days) ?day.windSpeed];
    return speeds.fold(0.0, (sum, speed) => sum + speed) / speeds.length;
  }

  /// Null when it is not in the record.
  WindDay? on(DateTime date) {
    if (days.isEmpty) return null;
    final index = date.difference(days.first.date).inDays;
    return index < 0 || index >= days.length ? null : days[index];
  }

  /// Whether its last day is in.
  bool get isOver =>
      days.isNotEmpty && days.last.date == DateTime.utc(year, 12, 31);

  /// Whether it has nearly all of its days, so it can stand beside other years.
  bool get isComparable => days.length >= 350;
}

/// Every day since 2009, as it was and as it would be with today's wind farms.
class CalmRecord {
  const CalmRecord({
    required this.days,
    required this.fleetMonth,
    required this.test,
  });

  /// In order, without gaps.
  final List<WindDay> days;

  /// The month whose wind farms count as today's.
  final DateTime fleetMonth;

  final EstimateTest test;

  DateTime get newest => days.last.date;

  List<int> get years => [
    for (var year = days.first.date.year; year <= newest.year; year++) year,
  ];

  /// The year to show first. Until March, that is last year, because the new one
  /// has few days.
  int get mainYear => newest.month < DateTime.march && years.length > 1
      ? newest.year - 1
      : newest.year;

  /// Null outside the record.
  WindDay? on(DateTime date) {
    final index = _indexOf(date);
    return index < 0 || index >= days.length ? null : days[index];
  }

  CalmYear year(int year, Fleet fleet) => CalmYear(
    year: year,
    fleet: fleet,
    days: days.sublist(
      _indexOf(DateTime.utc(year)).clamp(0, days.length),
      _indexOf(DateTime.utc(year + 1)).clamp(0, days.length),
    ),
  );

  /// The part of days with high pressure over Britain, among the days that would
  /// be calm with today's wind farms and among all days.
  ({double calm, double all}) get highPressure {
    final known = days.where((day) => day.weather != null);
    double part(Iterable<WindDay> days) =>
        days.where((day) => day.weather!.system == PressureSystem.high).length /
        days.length;
    return (
      calm: part(known.where((day) => day.isCalm(Fleet.today))),
      all: part(known),
    );
  }

  int _indexOf(DateTime date) => date.difference(days.first.date).inDays;
}
