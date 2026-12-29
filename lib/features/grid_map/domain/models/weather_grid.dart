import 'package:latlong2/latlong.dart';

import 'wind.dart';

/// Wind and air pressure at evenly spaced points around Great Britain.
///
/// The points are close enough for drawing, but not for reading the wind at one
/// wind farm, where the coast makes a difference of about 2 m/s.
class WeatherGrid {
  const WeatherGrid({required this.winds, required this.pressures});

  static const rows = 12;
  static const columns = 15;
  static const latitudeStep = 1.5;
  static const longitudeStep = 2.5;
  static const southWest = LatLng(46.5, -20);

  /// From the south-west corner, going east and then north.
  static final points = [
    for (var row = 0; row < rows; row++)
      for (var column = 0; column < columns; column++)
        positionOf(row.toDouble(), column.toDouble()),
  ];

  /// In the order of [points].
  final List<Wind> winds;

  /// In hPa, in the order of [points].
  final List<double> pressures;

  static LatLng positionOf(double row, double column) => LatLng(
    southWest.latitude + row * latitudeStep,
    southWest.longitude + column * longitudeStep,
  );

  /// The wind between the points around [place], or null outside the grid.
  Wind? windAt(LatLng place) {
    final row = (place.latitude - southWest.latitude) / latitudeStep;
    final column = (place.longitude - southWest.longitude) / longitudeStep;
    if (row < 0 || column < 0 || row > rows - 1 || column > columns - 1) {
      return null;
    }
    final south = row.floor().clamp(0, rows - 2);
    final west = column.floor().clamp(0, columns - 2);
    var east = 0.0;
    var north = 0.0;
    for (final (r, c) in const [(0, 0), (0, 1), (1, 0), (1, 1)]) {
      final weight =
          (r == 0 ? south + 1 - row : row - south) *
          (c == 0 ? west + 1 - column : column - west);
      final wind = winds[(south + r) * columns + west + c];
      east += wind.east * weight;
      north += wind.north * weight;
    }
    return Wind.towards(east: east, north: north);
  }
}
