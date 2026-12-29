import 'package:equatable/equatable.dart';

import 'generation_snapshot.dart';

/// Seven full UK days and today so far, in time order, ending with the newest
/// reported wind.
class GenerationHistory extends Equatable {
  const GenerationHistory({
    required this.snapshots,
    required this.fetchedAt,
    this.saved = false,
  }) : assert(snapshots.length > 0);

  final List<GenerationSnapshot> snapshots;
  final DateTime fetchedAt;

  /// Whether this is a copy, because the service was unreachable.
  final bool saved;

  GenerationSnapshot get latest => snapshots.last;

  /// The newest half hour that had started by [time], or the oldest one.
  GenerationSnapshot at(DateTime time) => snapshots.lastWhere(
    (snapshot) => !snapshot.start.isAfter(time),
    orElse: () => snapshots.first,
  );

  /// Elexon normally publishes a half hour within minutes of it ending.
  bool isDelayed(DateTime now) =>
      now.difference(latest.end) > const Duration(minutes: 90);

  @override
  List<Object?> get props => [snapshots, fetchedAt, saved];
}
