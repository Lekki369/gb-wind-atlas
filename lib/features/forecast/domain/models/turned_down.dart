/// Power that the grid told wind farms not to generate, in megawatts by
/// half-hour start.
class TurnedDown {
  const TurnedDown({
    required this.fetchedAt,
    required this.from,
    required this.through,
    required this.megawatts,
  });

  final DateTime fetchedAt;

  /// Every half hour from here to [through] is known.
  final DateTime from;
  final DateTime through;
  final Map<DateTime, double> megawatts;

  /// Null when it is not known. Zero when there was no instruction.
  double? during(DateTime start) =>
      start.isBefore(from) || !start.isBefore(through)
      ? null
      : megawatts[start] ?? 0;
}
