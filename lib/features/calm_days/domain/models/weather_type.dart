import 'package:equatable/equatable.dart';

enum PressureSystem {
  high('High pressure'),
  low('Low pressure');

  const PressureSystem(this.label);

  final String label;
}

/// A day's weather over Britain, from its Lamb weather type.
///
/// It is a pressure system, a wind direction or both. With neither, the wind was
/// light and came from no clear direction.
class WeatherType extends Equatable {
  const WeatherType({this.system, this.wind});

  /// Reads a code such as "A", "SW", "CNW" or "U".
  factory WeatherType.parse(String code) {
    if (code == 'U') return const WeatherType();
    final system = switch (code.isEmpty ? null : code[0]) {
      'A' => PressureSystem.high,
      'C' => PressureSystem.low,
      _ => null,
    };
    final direction = system == null ? code : code.substring(1);
    final wind = _winds[direction];
    if (wind == null && (system == null || direction.isNotEmpty)) {
      throw const FormatException('Unknown weather type.');
    }
    return WeatherType(system: system, wind: wind);
  }

  static const _winds = {
    'N': 'Northerly',
    'NE': 'North-easterly',
    'E': 'Easterly',
    'SE': 'South-easterly',
    'S': 'Southerly',
    'SW': 'South-westerly',
    'W': 'Westerly',
    'NW': 'North-westerly',
  };

  final PressureSystem? system;

  /// For example "South-westerly".
  final String? wind;

  String get name => switch ((system, wind)) {
    (null, null) => 'Light winds from no clear direction',
    (null, final wind?) => '$wind winds',
    (final system?, null) => '${system.label} over Britain',
    (final system?, final wind?) =>
      '${system.label} and ${wind.toLowerCase()} winds',
  };

  /// What this weather means for the wind.
  String get meaning => switch ((system, wind)) {
    (PressureSystem.high, _) =>
      'Winds are often light near the middle of a high.',
    (PressureSystem.low, _) =>
      'Winds circle a low, and are often light near its middle.',
    (null, null) =>
      'The pressure was almost the same all over Britain, so little made the '
          'air move.',
    // Buys Ballot's law, north of the equator.
    (null, _) =>
      'With your back to the wind, the lower pressure is on your left.',
  };

  @override
  List<Object?> get props => [system, wind];
}
