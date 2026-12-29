import 'package:flutter_test/flutter_test.dart';
import 'package:gb_wind_atlas/features/forecast/domain/models/official_forecast.dart';
import 'package:gb_wind_atlas/features/forecast/domain/models/turned_down.dart';
import 'package:gb_wind_atlas/features/forecast/domain/models/wind_forecast.dart';
import 'package:gb_wind_atlas/features/grid_map/domain/models/wind_farm.dart';
import 'package:gb_wind_atlas/features/overview/domain/models/generation_history.dart';
import 'package:gb_wind_atlas/features/overview/domain/models/generation_snapshot.dart';
import 'package:latlong2/latlong.dart';

import '../support/forecast_samples.dart';

void main() {
  final midnight = DateTime.utc(2026, 12, 28);
  DateTime at(int hour) => midnight.add(Duration(hours: hour));

  /// Our forecast is 1,000 MW for each metre per second.
  const farm = WindFarm(
    id: 'one',
    name: 'One',
    position: LatLng(54, 0),
    offshore: true,
    capacity: 20000,
    turbines: 10,
    opened: 2020,
    units: [],
  );

  GenerationHistory history(List<int> wind, {DateTime? from}) =>
      GenerationHistory(
        fetchedAt: midnight,
        snapshots: [
          for (final (index, megawatts) in wind.indexed)
            GenerationSnapshot(
              start: (from ?? midnight).add(Duration(minutes: 30 * index)),
              megawatts: {'WIND': megawatts},
            ),
        ],
      );

  TurnedDown turnedDown(
    Map<DateTime, double> megawatts, {
    required DateTime through,
  }) => TurnedDown(
    fetchedAt: midnight,
    from: midnight,
    through: through,
    megawatts: megawatts,
  );

  OfficialForecast official(
    Map<DateTime, int> dayAhead, [
    Map<DateTime, int> newest = const {},
  ]) =>
      OfficialForecast(fetchedAt: midnight, dayAhead: dayAhead, newest: newest);

  test('each hour covers the half hours before and after it', () {
    // Readings from 00:00 to 02:30.
    final forecast = WindForecast.compare(
      history: history([1000, 2000, 3000, 4000, 5000]),
      farms: const [farm],
      turnedDown: turnedDown({
        midnight.add(const Duration(minutes: 90)): 600,
      }, through: midnight.add(const Duration(minutes: 150))),
    );
    // 23:30 is not in the history.
    expect(forecast.hours[0].generated, isNull);
    expect(forecast.hours[1].generated, 2500);
    expect(forecast.hours[1].turnedDown, 0);
    expect(forecast.hours[2].generated, 4500);
    expect(forecast.hours[2].turnedDown, 300);
    expect(forecast.hours[2].possible, 4800);
    expect(forecast.hours[3].generated, isNull);
    expect(forecast.hours.last.time, at(47));
  });

  test('turned-down power that is not known yet is not zero', () {
    final forecast = WindForecast.compare(
      history: history([1000, 2000, 3000, 4000, 5000]),
      farms: const [farm],
      turnedDown: turnedDown(const {}, through: at(2)),
    );
    expect(forecast.hours[1].possible, 2500);
    expect(forecast.hours[2].generated, 4500);
    expect(forecast.hours[2].possible, isNull);
  });

  test('uses day-ahead forecasts until the newest reading ends', () {
    final forecast = WindForecast.compare(
      history: history([1000, 2000, 3000, 4000, 5000]),
      farms: const [farm],
      model: sampleModel(),
      official: official({at(2): 100, at(3): 100}, {at(2): 200, at(3): 200}),
      dayAheadWind: {
        at(2): [1],
        at(3): [1],
      },
      newestWind: {
        at(2): [2],
        at(3): [2],
      },
    );
    expect(forecast.hours[2].official, 100);
    expect(forecast.hours[2].ours, 1000);
    expect(forecast.hours[3].official, 200);
    expect(forecast.hours[3].ours, 2000);
  });

  test('scores both forecasts on the hours that have both', () {
    // 01:00 to 04:00 could have generated 3, 5, 7 and 9 GW.
    final forecast = WindForecast.compare(
      history: history(
        [2, 3, 3, 5, 5, 7, 7, 9, 9].map((w) => w * 1000).toList(),
      ),
      farms: const [farm],
      model: sampleModel(),
      turnedDown: turnedDown(const {}, through: at(5)),
      official: official({at(1): 4000, at(2): 4500, at(3): 7000, at(4): 1}),
      dayAheadWind: {
        at(1): [1],
        at(2): [6],
        at(3): [9],
      },
    );
    final score = forecast.score!;
    expect(score.hours, 3);
    // +1,000, -500 and 0.
    expect(score.official.error, 500);
    expect(score.official.bias, closeTo(500 / 3, 1e-9));
    // -2,000, +1,000 and +2,000.
    expect(score.ours.error, closeTo(5000 / 3, 1e-9));
    expect(score.ours.bias, closeTo(1000 / 3, 1e-9));
  });

  test('has no score while a part is missing', () {
    WindForecast compare({TurnedDown? down}) => WindForecast.compare(
      history: history([1000, 2000, 3000]),
      farms: const [farm],
      model: sampleModel(),
      turnedDown: down,
      official: official({at(1): 4000}),
      dayAheadWind: {
        at(1): [1],
      },
    );
    expect(compare().score, isNull);
    expect(
      compare(down: turnedDown(const {}, through: at(2))).score,
      isNotNull,
    );
  });

  test('tomorrow is a whole UK day, also when the clocks change', () {
    WindForecast from(DateTime start) => WindForecast.compare(
      history: history([1000], from: start),
      farms: const [farm],
    );
    final winter = from(DateTime.utc(2026, 12, 28, 21)).tomorrow;
    expect(winter.first.time, DateTime.utc(2026, 12, 29));
    expect(winter, hasLength(24));

    final summer = from(DateTime.utc(2026, 7, 1, 22, 30)).tomorrow;
    // The reading ends at midnight in the UK, on 2 July.
    expect(summer.first.time, DateTime.utc(2026, 7, 2, 23));
    expect(summer, hasLength(24));

    expect(from(DateTime.utc(2026, 10, 24, 12)).tomorrow, hasLength(25));
    expect(from(DateTime.utc(2026, 3, 28, 12)).tomorrow, hasLength(23));
  });
}
