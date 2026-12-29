import 'package:fpdart/fpdart.dart';

import '../../../core/domain/failures/failure.dart';
import '../../../core/domain/uk_time.dart';
import '../../../core/infrastructure/copies.dart';
import '../../../core/infrastructure/elexon_service.dart';
import '../domain/models/generation_history.dart';
import '../domain/models/generation_snapshot.dart';

final class GenerationRepository {
  const GenerationRepository({
    required this.service,
    required this.copies,
    required this.now,
  });

  static const _fullDays = Duration(days: 7);

  final ElexonService service;
  final Copies copies;
  final DateTime Function() now;

  /// Seven full days and today, or a copy when Elexon cannot be reached.
  Future<Either<Failure, GenerationHistory>> latest() => copies.load(
    name: 'overview.generation',
    decode: _decode,
    encode: _encode,
    fetchedAt: (history) => history.fetchedAt,
    isFresh: (_) => false,
    fetch: (stored) => _fetch(stored?.snapshots ?? const []),
  );

  /// Adds the days that [known] is missing.
  Future<GenerationHistory> _fetch(List<GenerationSnapshot> known) async {
    final fetchedAt = now();
    final begin = ukMidnight(toUkTime(fetchedAt).subtract(_fullDays));
    final byStart = {
      for (final snapshot in known)
        if (!snapshot.start.isBefore(begin)) snapshot.start: snapshot,
    };
    final from = toUkTime(_firstToLoad(byStart.values, begin));
    final to = toUkTime(fetchedAt);
    final demandRequest = _orNull(service.fetchDemand(from: from, to: to));
    final priceRequest = _orNull(
      service.fetchMarketPrices(from: ukMidnight(from), to: fetchedAt),
    );
    final readings = await service.fetchFuelHalfHourly(from: from, to: to);
    final demand = await demandRequest;
    final prices = await priceRequest;

    final megawatts = <DateTime, Map<String, int>>{};
    for (final reading in readings) {
      if (!reading.start.isBefore(begin) && !reading.start.isAfter(fetchedAt)) {
        (megawatts[reading.start] ??= {})[reading.code] = reading.megawatts;
      }
    }
    if (!megawatts.values.any((codes) => codes.containsKey('WIND'))) {
      throw const FormatException('No wind generation was reported.');
    }
    for (final MapEntry(key: start, value: codes) in megawatts.entries) {
      final before = byStart[start];
      byStart[start] = GenerationSnapshot(
        start: start,
        megawatts: codes,
        demand: demand == null ? before?.demand : demand[start],
        price: prices == null ? before?.price : prices[start],
      );
    }
    final snapshots = byStart.values.toList()
      ..sort((a, b) => a.start.compareTo(b.start));
    final lastWind = snapshots.lastIndexWhere((s) => s.wind != null);
    return GenerationHistory(
      snapshots: snapshots.sublist(0, lastWind + 1),
      fetchedAt: fetchedAt,
    );
  }

  /// The newest day is loaded again in case Elexon has corrected it, and so is
  /// everything since a half hour that is missing its demand or price.
  DateTime _firstToLoad(Iterable<GenerationSnapshot> kept, DateTime begin) {
    if (kept.isEmpty ||
        kept.first.start.difference(begin) > const Duration(hours: 1)) {
      return begin;
    }
    final newestDay = kept.last.start.subtract(const Duration(days: 1));
    final gap = kept
        .where((s) => s.demand == null || s.price == null)
        .firstOrNull
        ?.start;
    return gap != null && gap.isBefore(newestDay) ? gap : newestDay;
  }

  /// Demand and prices are separate feeds. Losing one must not hide generation.
  Future<Map<DateTime, T>?> _orNull<T>(Future<Map<DateTime, T>> request) async {
    try {
      return await request;
    } on Failure {
      return null;
    } on FormatException {
      return null;
    }
  }

  static Object _encode(GenerationHistory history) => {
    'fetchedAt': history.fetchedAt.toIso8601String(),
    'snapshots': [
      for (final snapshot in history.snapshots)
        {
          'start': snapshot.start.toIso8601String(),
          'megawatts': snapshot.megawatts,
          'demand': snapshot.demand,
          'price': snapshot.price,
        },
    ],
  };

  static GenerationHistory _decode(Object? body) {
    if (body
        case {
          'fetchedAt': final String fetchedAt,
          'snapshots': final List<Object?> rows,
        }
        when rows.isNotEmpty) {
      return GenerationHistory(
        snapshots: rows.map(_decodeSnapshot).toList(growable: false),
        fetchedAt: DateTime.parse(fetchedAt),
        saved: true,
      );
    }
    throw const FormatException('Invalid saved generation.');
  }

  static GenerationSnapshot _decodeSnapshot(Object? row) {
    if (row case {
      'start': final String start,
      'megawatts': final Map<String, Object?> megawatts,
      'demand': final int? demand,
      'price': final num? price,
    }) {
      return GenerationSnapshot(
        start: DateTime.parse(start),
        megawatts: {
          for (final MapEntry(:key, :value) in megawatts.entries)
            if (value is int) key: value,
        },
        demand: demand,
        price: price?.toDouble(),
      );
    }
    throw const FormatException('Invalid saved snapshot.');
  }
}
