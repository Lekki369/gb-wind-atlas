import 'package:latlong2/latlong.dart';

/// A wind farm of at least 100 MW that reports to Elexon.
class WindFarm {
  const WindFarm({
    required this.id,
    required this.name,
    required this.position,
    required this.offshore,
    required this.capacity,
    required this.turbines,
    required this.opened,
    required this.units,
  });

  final String id;
  final String name;
  final LatLng position;
  final bool offshore;

  /// In megawatts.
  final int capacity;
  final int turbines;

  /// Null while any part of it is still being built.
  final int? opened;

  /// Elexon's codes for the parts of this farm.
  final List<String> units;
}

/// Planned megawatts by farm ID, then by half-hour start.
///
/// A half hour is absent when any part of the farm sent no plan for it.
typedef PlannedOutput = Map<String, Map<DateTime, double>>;
