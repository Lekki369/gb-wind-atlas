import 'package:flutter_test/flutter_test.dart';
import 'package:gb_wind_atlas/features/market/domain/models/market_day.dart';
import 'package:gb_wind_atlas/features/overview/domain/models/generation_snapshot.dart';

void main() {
  /// Half hours from [start], each with a price and wind in megawatts.
  List<GenerationSnapshot> halfHours(
    DateTime start,
    List<(double? price, int? wind)> values,
  ) => [
    for (final (index, (price, wind)) in values.indexed)
      GenerationSnapshot(
        start: start.add(Duration(minutes: 30 * index)),
        megawatts: {'WIND': ?wind},
        price: price,
      ),
  ];

  final midnight = DateTime.utc(2026, 12, 28);

  test('averages match a calculation by hand', () {
    final day = MarketDay.split(
      halfHours(midnight, [(100, 1000), (20, 3000), (-10, 6000)]),
    ).single;
    // (100 + 20 - 10) / 3
    expect(day.averagePrice, closeTo(36.6667, 0.0001));
    // (100 x 1000 + 20 x 3000 - 10 x 6000) / 10,000
    expect(day.windPrice, 10);
    expect(day.averageWind, closeTo(3333.33, 0.01));
    expect(day.isFinished, isFalse);
    expect(day.through, DateTime.utc(2026, 12, 28, 1, 30));
  });

  test('a missing price or wind reading leaves no average', () {
    for (final gap in [(null, 5000), (50.0, null)]) {
      final day = MarketDay.split(
        halfHours(midnight, [(100, 1000), gap, (20, 3000)]),
      ).single;
      expect(day.missing, 1);
      expect(day.averagePrice, isNull);
      expect(day.windPrice, isNull);
      expect(day.averageWind, isNull);
    }
  });

  test('a half hour that never arrived counts as missing', () {
    final [first, _, third] = halfHours(midnight, [
      (100, 1000),
      (50, 2000),
      (20, 3000),
    ]);
    final day = MarketDay.split([first, third]).single;
    expect(day.missing, 1);
    expect(day.averagePrice, isNull);
  });

  test('calm all day means no price for wind', () {
    final day = MarketDay.split(halfHours(midnight, [(90, 0), (80, 0)])).single;
    expect(day.averagePrice, 85);
    expect(day.windPrice, isNull);
  });

  test('joins neighbouring half hours below zero', () {
    final day = MarketDay.split(
      halfHours(midnight, [
        (-1, 1),
        (0, 1),
        (-2, 1),
        (-5, 1),
        (-3, 1),
        (null, 1),
        (-4, 1),
      ]),
    ).single;
    DateTime at(int position) => midnight.add(Duration(minutes: 30 * position));
    expect(day.belowZero, [
      (start: at(0), end: at(1)),
      (start: at(2), end: at(5)),
      (start: at(6), end: at(7)),
    ]);
    expect(day.timeBelowZero, const Duration(minutes: 150));
  });

  test('splits at UK midnight, including when the clocks change', () {
    for (final (start, length) in [
      (DateTime.utc(2026, 3, 29), 46),
      (DateTime.utc(2026, 10, 24, 23), 50),
      (DateTime.utc(2026, 6, 30, 23), 48),
    ]) {
      final [day, next] = MarketDay.split(
        halfHours(start, List.filled(length + 1, (60, 9000))),
      );
      expect(day.length, length);
      expect(day.halfHours, hasLength(length));
      expect(day.isFinished, isTrue);
      expect(day.missing, 0);
      expect(day.averagePrice, 60);
      expect(next.halfHours, hasLength(1));
      expect(next.isFinished, isFalse);
    }
  });
}
