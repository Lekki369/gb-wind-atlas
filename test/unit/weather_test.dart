import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:gb_wind_atlas/features/grid_map/domain/isobars.dart';
import 'package:gb_wind_atlas/features/grid_map/domain/models/weather_grid.dart';
import 'package:gb_wind_atlas/features/grid_map/domain/models/weather_history.dart';
import 'package:gb_wind_atlas/features/grid_map/domain/models/wind.dart';
import 'package:latlong2/latlong.dart';

void main() {
  WeatherGrid grid({
    Wind Function(LatLng place)? wind,
    double Function(LatLng place)? pressure,
  }) => WeatherGrid(
    winds: [
      for (final place in GridShape.live.points)
        wind?.call(place) ?? const Wind(speed: 10, from: 270),
    ],
    pressures: [
      for (final place in GridShape.live.points) pressure?.call(place) ?? 1013,
    ],
  );

  group('wind', () {
    test('blows away from where it comes from', () {
      const westerly = Wind(speed: 10, from: 270);
      expect(westerly.east, closeTo(10, 1e-9));
      expect(westerly.north, closeTo(0, 1e-9));
      const northerly = Wind(speed: 10, from: 0);
      expect(northerly.east, closeTo(0, 1e-9));
      expect(northerly.north, closeTo(-10, 1e-9));
    });

    test('keeps its speed and direction through its parts', () {
      for (final from in [1.0, 90.0, 135.0, 225.0, 359.0]) {
        final wind = Wind(speed: 12, from: from);
        final again = Wind.towards(east: wind.east, north: wind.north);
        expect(again.speed, closeTo(12, 1e-9));
        expect(again.from, closeTo(from, 1e-9));
      }
    });

    test('names the nearest compass point', () {
      const names = {
        0: 'north',
        22: 'north',
        23: 'north-east',
        180: 'south',
        225: 'south-west',
        337: 'north-west',
        338: 'north',
        360: 'north',
      };
      for (final MapEntry(key: from, value: name) in names.entries) {
        expect(Wind(speed: 1, from: from.toDouble()).compassPoint, name);
      }
    });
  });

  group('wind between points', () {
    test('is exact at a point and halfway in the middle', () {
      final weather = grid(
        wind: (place) => Wind(speed: 30 + place.longitude, from: 270),
      );
      expect(weather.windAt(const LatLng(54, 0))!.speed, closeTo(30, 1e-9));
      expect(
        weather.windAt(const LatLng(54.75, 1.25))!.speed,
        closeTo(31.25, 1e-9),
      );
    });

    test('blends direction, not only speed', () {
      final weather = grid(
        wind: (place) =>
            Wind(speed: 10, from: place.longitude <= 0 ? 270 : 180),
      );
      final between = weather.windAt(const LatLng(54, 1.25))!;
      expect(between.from, closeTo(225, 1e-9));
      expect(between.speed, closeTo(10 / math.sqrt2, 1e-9));
    });

    test('is unknown outside the grid', () {
      final weather = grid();
      expect(weather.windAt(const LatLng(46.5, -20)), isNotNull);
      expect(weather.windAt(const LatLng(63, 15)), isNotNull);
      expect(weather.windAt(const LatLng(46.4, 0)), isNull);
      expect(weather.windAt(const LatLng(54, 15.1)), isNull);
    });
  });

  group('pressure lines', () {
    test('are straight and evenly spaced when pressure rises evenly', () {
      // 1 hPa at the south edge above a line, and 2 hPa more each degree north.
      final lines = drawIsobars(
        grid(pressure: (place) => 1001 + (place.latitude - 46.5) * 2),
      );
      expect(lines.map((line) => line.pressure), [
        for (var pressure = 1004; pressure <= 1032; pressure += 4) pressure,
      ]);
      for (final (:pressure, :points) in lines) {
        for (final point in points) {
          expect(point.latitude, closeTo(46.5 + (pressure - 1001) / 2, 1e-6));
        }
        expect(
          {points.first.longitude, points.last.longitude},
          {-20.0, 15.0},
          reason: 'the line should cross the whole map',
        );
      }
    });

    test('close around a low', () {
      double low(LatLng place) =>
          981 +
          (math.pow(place.latitude - 54, 2) +
                  math.pow((place.longitude + 2.5) / 1.7, 2)) /
              3;
      final lines = drawIsobars(grid(pressure: low));
      final closed = lines.where((l) => l.points.first == l.points.last);
      expect(
        closed.map((line) => line.pressure),
        containsAll([984, 988, 992, 996]),
      );
      for (final (:pressure, :points) in lines) {
        for (final point in points) {
          expect(low(point), closeTo(pressure, 0.3));
        }
      }
    });

    test('never cross or branch where two lows meet', () {
      final lines = drawIsobars(
        grid(
          pressure: (place) =>
              1000.3 +
              math.pow((place.longitude + 2.5) / 3, 2) -
              math.pow((place.latitude - 54.75) / 2, 2).toDouble(),
        ),
      );
      final through = lines.where((line) => line.pressure == 1000);
      expect(through, hasLength(2));
      final points = through.expand((line) => line.points).toList();
      expect(points.toSet(), hasLength(points.length));
    });

    test('are not drawn when the pressure is the same everywhere', () {
      expect(drawIsobars(grid()), isEmpty);
      expect(findCentres(grid()), isEmpty);
    });
  });

  group('the middle of a high or a low', () {
    double Function(LatLng) around(LatLng middle, double pressure, int sign) =>
        (place) =>
            pressure +
            sign *
                (math.pow(place.latitude - middle.latitude, 2) +
                    math.pow((place.longitude - middle.longitude) / 1.7, 2)) /
                4;

    test('is found where it is', () {
      const middle = LatLng(54, 0);
      final [high] = findCentres(grid(pressure: around(middle, 1031, -1)));
      expect((high.high, high.pressure), (true, 1031));
      expect(high.place, middle);
      final [low] = findCentres(grid(pressure: around(middle, 968, 1)));
      expect((low.high, low.pressure), (false, 968));
      expect(low.place, middle);
    });

    test('is not marked when it is off the map', () {
      const north = LatLng(75, 0);
      expect(findCentres(grid(pressure: around(north, 1040, -1))), isEmpty);
    });
  });

  test('each hour covers the half hours on both sides of it', () {
    final hour = WeatherHour(grid: grid(), farmWinds: const {});
    final weather = WeatherHistory(
      fetchedAt: DateTime.utc(2026, 12, 28),
      hours: {DateTime.utc(2026, 12, 28): hour},
    );
    WeatherHour? during(int day, int h, int minute) =>
        weather.during(DateTime.utc(2026, 12, day, h, minute));
    expect(during(27, 23, 0), isNull);
    expect(during(27, 23, 30), same(hour));
    expect(during(28, 0, 0), same(hour));
    expect(during(28, 0, 30), isNull);
  });
}
