import 'dart:math' as math;

import 'package:equatable/equatable.dart';

class Wind extends Equatable {
  const Wind({required this.speed, required this.from});

  /// Wind with these parts towards the east and the north.
  factory Wind.towards({required double east, required double north}) => Wind(
    speed: math.sqrt(east * east + north * north),
    from: (math.atan2(-east, -north) * 180 / math.pi) % 360,
  );

  static const _compass = [
    'north',
    'north-east',
    'east',
    'south-east',
    'south',
    'south-west',
    'west',
    'north-west',
  ];

  /// In metres per second.
  final double speed;

  /// Where it blows from, in degrees clockwise from north.
  final double from;

  double get east => -speed * math.sin(from * math.pi / 180);

  double get north => -speed * math.cos(from * math.pi / 180);

  /// For example "south-west".
  String get compassPoint => _compass[((from + 22.5) ~/ 45) % 8];

  @override
  List<Object?> get props => [speed, from];
}
