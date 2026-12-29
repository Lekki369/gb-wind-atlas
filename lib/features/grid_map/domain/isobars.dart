import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

import 'models/weather_grid.dart';

/// A line through places with the same air pressure, in hPa. A closed line ends
/// where it started.
typedef Isobar = ({int pressure, List<LatLng> points});

/// How many steps each side of a grid cell is divided into. On every grid, a step
/// is about 0.4° of latitude, which is short enough for lines to look curved.
int _detailOf(GridShape shape) => (shape.latitudeStep / 0.4).round();

/// Lines every [step] hPa, found by marching squares on a finer, smoothed copy
/// of [grid].
List<Isobar> drawIsobars(WeatherGrid grid, {int step = 4}) {
  final (:values, :rows, :columns) = _finePressures(grid);
  final detail = _detailOf(grid.shape);
  final lowest = values.reduce(math.min);
  final highest = values.reduce(math.max);

  return [
    for (
      var pressure = (lowest / step).ceil() * step;
      pressure <= highest;
      pressure += step
    )
      for (final line in _contour(values, rows, columns, pressure.toDouble()))
        (
          pressure: pressure,
          points: [
            for (final (row, column) in line)
              grid.shape.positionOf(row / detail, column / detail),
          ],
        ),
  ];
}

/// The middle of a high or a low.
typedef PressureCentre = ({bool high, int pressure, LatLng place});

/// Every place inside [grid] whose pressure is the highest or the lowest for at
/// least two points of the grid in each direction.
List<PressureCentre> findCentres(WeatherGrid grid) {
  final (:values, :rows, :columns) = _finePressures(grid);
  final detail = _detailOf(grid.shape);
  final reach = 2 * detail;
  final centres = <PressureCentre>[];
  for (var row = 1; row < rows - 1; row++) {
    for (var column = 1; column < columns - 1; column++) {
      final value = values[row * columns + column];
      // Stops at the first value around it that fails.
      bool every(bool Function(double other) test) {
        final (north, east) = (
          math.min(rows - 1, row + reach),
          math.min(columns - 1, column + reach),
        );
        for (var r = math.max(0, row - reach); r <= north; r++) {
          for (var c = math.max(0, column - reach); c <= east; c++) {
            final itself = r == row && c == column;
            if (!itself && !test(values[r * columns + c])) return false;
          }
        }
        return true;
      }

      final high = every((other) => other < value);
      if (!high && !every((other) => other > value)) continue;
      centres.add((
        high: high,
        pressure: value.round(),
        place: grid.shape.positionOf(row / detail, column / detail),
      ));
    }
  }
  return centres;
}

({List<double> values, int rows, int columns}) _finePressures(
  WeatherGrid grid,
) {
  final GridShape(:rows, :columns) = grid.shape;
  final detail = _detailOf(grid.shape);
  final fineRows = [
    for (var row = 0; row < rows; row++)
      _refine(
        grid.pressures.sublist(row * columns, (row + 1) * columns),
        detail,
      ),
  ];
  final fineColumns = [
    for (var column = 0; column < fineRows.first.length; column++)
      _refine([for (final row in fineRows) row[column]], detail),
  ];
  return (
    values: [
      for (var row = 0; row < fineColumns.first.length; row++)
        for (final column in fineColumns) column[row],
    ],
    rows: fineColumns.first.length,
    columns: fineColumns.length,
  );
}

/// Fills in between [values] with a Catmull-Rom curve, then softens it a little.
///
/// Without that, tiny differences where the pressure is nearly flat turn into
/// spikes in the lines.
List<double> _refine(List<double> values, int detail) {
  // Past each end, the pressure keeps changing as it did up to it.
  final v = [
    2 * values.first - values[1],
    ...values,
    2 * values.last - values[values.length - 2],
  ];
  var fine = [
    for (var i = 1; i < values.length; i++)
      for (final t in [for (var n = 0; n < detail; n++) n / detail])
        v[i] +
            t / 2 * (v[i + 1] - v[i - 1]) +
            t * t / 2 * (2 * v[i - 1] - 5 * v[i] + 4 * v[i + 1] - v[i + 2]) +
            t * t * t / 2 * (3 * (v[i] - v[i + 1]) + v[i + 2] - v[i - 1]),
    values.last,
  ];
  for (var pass = 0; pass < 4; pass++) {
    fine = [
      fine.first,
      for (var i = 1; i < fine.length - 1; i++)
        (fine[i - 1] + 2 * fine[i] + fine[i + 1]) / 4,
      fine.last,
    ];
  }
  return fine;
}

typedef _Point = (double row, double column);

List<List<_Point>> _contour(
  List<double> values,
  int rows,
  int columns,
  double level,
) {
  // Where the level crosses each side of a cell, and which crossings join up.
  // A side is numbered by its south-west corner, and whether it goes north.
  final crossings = <int, _Point>{};
  final joined = <int, List<int>>{};

  for (var row = 0; row < rows - 1; row++) {
    for (var column = 0; column < columns - 1; column++) {
      double corner(int north, int east) =>
          values[(row + north) * columns + column + east];
      bool above(int north, int east) => corner(north, east) >= level;

      int? cross(int north, int east, {required bool goesNorth}) {
        final (farNorth, farEast) = goesNorth ? (1, east) : (north, 1);
        if (above(north, east) == above(farNorth, farEast)) return null;
        final near = corner(north, east);
        final along = (level - near) / (corner(farNorth, farEast) - near);
        final side =
            ((row + north) * columns + column + east) * 2 + (goesNorth ? 1 : 0);
        crossings[side] = goesNorth
            ? (row + along, (column + east).toDouble())
            : ((row + north).toDouble(), column + along);
        return side;
      }

      final south = cross(0, 0, goesNorth: false);
      final north = cross(1, 0, goesNorth: false);
      final west = cross(0, 0, goesNorth: true);
      final east = cross(0, 1, goesNorth: true);
      final sides = [?south, ?east, ?north, ?west];
      if (sides.isEmpty) continue;

      final List<(int, int)> pairs;
      if (sides case [final one, final other]) {
        pairs = [(one, other)];
      } else {
        // Two lines pass through. The middle shows which corners they cut off.
        final middle =
            (corner(0, 0) + corner(0, 1) + corner(1, 0) + corner(1, 1)) / 4;
        pairs = (middle >= level) == above(0, 0)
            ? [(south!, east!), (north!, west!)]
            : [(south!, west!), (north!, east!)];
      }
      for (final (one, other) in pairs) {
        (joined[one] ??= []).add(other);
        (joined[other] ??= []).add(one);
      }
    }
  }

  // Follow the open lines from their ends first, then the closed ones.
  final starts = [
    ...joined.keys.where((side) => joined[side]!.length == 1),
    ...joined.keys,
  ];
  final lines = <List<_Point>>[];
  for (final start in starts) {
    if (!joined.containsKey(start)) continue;
    final line = <_Point>[];
    for (int? side = start; side != null;) {
      line.add(crossings[side]!);
      final next = joined.remove(side)!;
      side = next.where(joined.containsKey).firstOrNull;
      if (side == null && line.length > 2 && next.contains(start)) {
        line.add(line.first);
      }
    }
    lines.add(line);
  }
  return lines;
}
