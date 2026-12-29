import 'package:latlong2/latlong.dart';

import 'wind.dart';

/// Where the points of a weather grid are. They are evenly spaced.
class GridShape {
  const GridShape({
    required this.southWest,
    required this.rows,
    required this.columns,
    required this.latitudeStep,
    required this.longitudeStep,
  });

  /// Around Great Britain, for the live map.
  static const live = GridShape(
    southWest: LatLng(46.5, -20),
    rows: 12,
    columns: 15,
    latitudeStep: 1.5,
    longitudeStep: 2.5,
  );

  final LatLng southWest;
  final int rows;
  final int columns;
  final double latitudeStep;
  final double longitudeStep;

  /// From the south-west corner, going east and then north.
  List<LatLng> get points => [
    for (var row = 0; row < rows; row++)
      for (var column = 0; column < columns; column++)
        positionOf(row.toDouble(), column.toDouble()),
  ];

  LatLng get northEast => positionOf(rows - 1, columns - 1);

  LatLng positionOf(double row, double column) => LatLng(
    southWest.latitude + row * latitudeStep,
    southWest.longitude + column * longitudeStep,
  );
}

/// Wind and air pressure at evenly spaced points around Great Britain.
///
/// The points are close enough for drawing, but not for reading the wind at one
/// wind farm, where the coast makes a difference of about 2 m/s.
class WeatherGrid {
  const WeatherGrid({
    required this.winds,
    required this.pressures,
    this.shape = GridShape.live,
  });

  final GridShape shape;

  /// In the order of the shape's points.
  final List<Wind> winds;

  /// In hPa, in the order of the shape's points.
  final List<double> pressures;

  /// The wind between the points around [place], or null outside the grid.
  Wind? windAt(LatLng place) {
    final GridShape(:southWest, :rows, :columns) = shape;
    final row = (place.latitude - southWest.latitude) / shape.latitudeStep;
    final column =
        (place.longitude - southWest.longitude) / shape.longitudeStep;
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
