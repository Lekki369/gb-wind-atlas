import 'package:equatable/equatable.dart';

import '../../../../core/domain/uk_time.dart';
import '../../../overview/domain/models/generation_snapshot.dart';

/// A run of half hours with a price below zero.
typedef BelowZero = ({DateTime start, DateTime end});

/// Price and wind over one UK calendar day, or over today so far.
class MarketDay extends Equatable {
  const MarketDay({
    required this.start,
    required this.finish,
    required this.through,
    required this.halfHours,
  });

  static const _halfHour = Duration(minutes: 30);

  /// Midnight at each end, in UTC.
  final DateTime start;
  final DateTime finish;

  /// Where the readings stop. This is before [finish] only for today.
  final DateTime through;
  final List<GenerationSnapshot> halfHours;

  /// Groups [snapshots], which are in time order.
  static List<MarketDay> split(List<GenerationSnapshot> snapshots) {
    final byDay = <DateTime, List<GenerationSnapshot>>{};
    for (final snapshot in snapshots) {
      (byDay[ukMidnight(toUkTime(snapshot.start))] ??= []).add(snapshot);
    }
    return [
      for (final MapEntry(key: start, value: halfHours) in byDay.entries)
        MarketDay(
          start: start,
          finish: _nextMidnight(start),
          through: start == byDay.keys.last
              ? halfHours.last.end
              : _nextMidnight(start),
          halfHours: halfHours,
        ),
    ];
  }

  static DateTime _nextMidnight(DateTime start) =>
      ukMidnight(toUkTime(start).add(const Duration(days: 1)));

  bool get isFinished => through == finish;

  bool contains(DateTime time) =>
      !time.isBefore(start) && time.isBefore(finish);

  /// How many half hours after midnight [time] is.
  int position(DateTime time) =>
      time.difference(start).inMinutes ~/ _halfHour.inMinutes;

  /// Usually 48, but 46 or 50 when the clocks change.
  int get length => position(finish);

  /// How many half hours have no price or no wind.
  int get missing =>
      position(through) -
      halfHours.where((h) => h.price != null && h.wind != null).length;

  /// The averages are null when anything is missing, because an average of the
  /// remaining half hours would mislead.
  double? get averagePrice => _average((_) => 1);

  /// Each price counts in proportion to the wind generated at the time.
  double? get windPrice => _average((halfHour) => halfHour.wind!);

  double? get averageWind {
    if (missing > 0) return null;
    return halfHours.fold(0, (sum, h) => sum + h.wind!) / halfHours.length;
  }

  double? _average(int Function(GenerationSnapshot halfHour) weigh) {
    if (missing > 0) return null;
    var sum = 0.0;
    var weights = 0;
    for (final halfHour in halfHours) {
      final weight = weigh(halfHour);
      sum += halfHour.price! * weight;
      weights += weight;
    }
    return weights == 0 ? null : sum / weights;
  }

  List<BelowZero> get belowZero {
    final runs = <BelowZero>[];
    for (final halfHour in halfHours) {
      final price = halfHour.price;
      if (price == null || price >= 0) continue;
      if (runs.lastOrNull case final run? when run.end == halfHour.start) {
        runs.last = (start: run.start, end: halfHour.end);
      } else {
        runs.add((start: halfHour.start, end: halfHour.end));
      }
    }
    return runs;
  }

  Duration get timeBelowZero => belowZero.fold(
    Duration.zero,
    (total, run) => total + run.end.difference(run.start),
  );

  @override
  List<Object?> get props => [start, finish, through, halfHours];
}
