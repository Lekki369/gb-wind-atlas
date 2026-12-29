import 'dart:math' as math;

import 'package:equatable/equatable.dart';

import 'fuel.dart';
import 'interconnector.dart';

/// Average power over one half hour, in megawatts, and its market price.
///
/// A code that Elexon did not report is absent from [megawatts]. Totals that
/// depend on it are null, so a gap never looks like zero.
class GenerationSnapshot extends Equatable {
  const GenerationSnapshot({
    required this.start,
    required this.megawatts,
    this.demand,
    this.price,
  });

  final DateTime start;
  final Map<String, int> megawatts;
  final int? demand;

  /// Pounds per megawatt hour. It can be below zero.
  final double? price;

  DateTime get end => start.add(const Duration(minutes: 30));

  int? get wind => outputOf(Fuel.wind);

  int? outputOf(Fuel fuel) => _sum(fuel.codes);

  /// Imports minus exports.
  int? get netImports => importsThrough(Interconnector.values);

  int? importsThrough(Iterable<Interconnector> cables) =>
      _sum([for (final cable in cables) cable.code]);

  /// Generation in Great Britain. Storage that is charging counts as zero.
  int? get totalGeneration {
    var total = 0;
    for (final fuel in Fuel.values) {
      final output = outputOf(fuel);
      if (output == null) return null;
      total += math.max(0, output);
    }
    return total;
  }

  double? get windShare {
    final total = totalGeneration;
    final output = wind;
    if (output == null || total == null || total == 0) return null;
    return output / total;
  }

  int? _sum(List<String> codes) {
    var total = 0;
    for (final code in codes) {
      final value = megawatts[code];
      if (value == null) return null;
      total += value;
    }
    return total;
  }

  @override
  List<Object?> get props => [start, megawatts, demand, price];
}
