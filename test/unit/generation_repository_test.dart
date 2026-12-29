import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:gb_wind_atlas/core/domain/failures/failure.dart';
import 'package:gb_wind_atlas/core/domain/uk_time.dart';
import 'package:gb_wind_atlas/core/infrastructure/copies.dart';
import 'package:gb_wind_atlas/core/infrastructure/elexon_service.dart';
import 'package:gb_wind_atlas/core/infrastructure/json_client.dart';
import 'package:gb_wind_atlas/core/infrastructure/published_files.dart';
import 'package:gb_wind_atlas/features/overview/domain/models/generation_history.dart';
import 'package:gb_wind_atlas/features/overview/infrastructure/generation_repository.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../support/memory_store.dart';

void main() {
  final fuel = File('test/fixtures/fuelhh.json').readAsStringSync();
  final demand = File('test/fixtures/demand.json').readAsStringSync();
  final prices = File('test/fixtures/market_index.json').readAsStringSync();
  final now = DateTime.utc(2026, 12, 28, 17, 40);

  late MemoryStore device;
  setUp(() => device = MemoryStore());

  GenerationRepository repository(
    Future<http.Response> Function(http.Request) handler, {
    DateTime? at,
  }) {
    final json = JsonClient(MockClient(handler));
    return GenerationRepository(
      service: ElexonService(json),
      copies: Copies(store: device, published: PublishedFiles(json, null)),
      now: () => at ?? now,
    );
  }

  Future<http.Response> online(http.Request request) async =>
      http.Response(switch (request.url.pathSegments) {
        [..., 'FUELHH'] => fuel,
        [..., 'MID', 'stream'] => prices,
        _ => demand,
      }, 200);

  GenerationHistory expectHistory(Either<Failure, GenerationHistory> result) =>
      result.getOrElse((failure) => fail('Unexpected ${failure.code}'));

  test('reads a real Elexon response in time order', () async {
    final history = expectHistory(await repository(online).latest());
    expect(history.snapshots, hasLength(3));
    expect(history.latest.start, DateTime.utc(2026, 12, 28, 17));
    expect(history.latest.wind, 16850);
    expect(history.latest.demand, isNotNull);
    expect(history.latest.netImports, 2380);
    expect(history.latest.price, 72.28);
    expect(history.saved, isFalse);
    expect(history.isDelayed(now), isFalse);
    expect(history.isDelayed(DateTime.utc(2026, 12, 28, 19, 1)), isTrue);
  });

  test('asks for settlement dates in UK time', () async {
    final dates = <String>{};
    await repository((request) {
      if (request.url.queryParameters['settlementDateTo'] case final date?) {
        dates.add(date);
      }
      return online(request);
    }, at: DateTime.utc(2026, 7, 1, 23, 10)).latest();
    expect(dates, {'2026-07-02'});
  });

  test('losing demand or prices keeps generation', () async {
    Future<GenerationHistory> without(String feed) async => expectHistory(
      await repository(
        (request) async => request.url.path.contains(feed)
            ? http.Response('', 503)
            : online(request),
      ).latest(),
    );
    final noDemand = await without('outturn');
    expect(noDemand.latest.wind, 16850);
    expect(noDemand.latest.demand, isNull);
    expect(noDemand.latest.price, isNotNull);

    device.texts.clear();
    final noPrices = await without('MID');
    expect(noPrices.latest.wind, 16850);
    expect(noPrices.latest.demand, isNotNull);
    expect(noPrices.latest.price, isNull);
  });

  test('a price of zero with no volume is a missing price', () async {
    final rows = (jsonDecode(prices) as List<Object?>)
        .cast<Map<String, Object?>>();
    for (final row in rows) {
      if (row['startTime'] == '2026-12-28T17:00:00Z') {
        row['price'] = 0;
        row['volume'] = 0;
      }
    }
    final history = expectHistory(
      await repository(
        (request) async => request.url.path.contains('MID')
            ? http.Response(jsonEncode(rows), 200)
            : online(request),
      ).latest(),
    );
    expect(history.latest.price, isNull);
    expect(history.snapshots.first.price, isNotNull);
  });

  test('ignores malformed rows and half hours in the future', () async {
    final body = jsonDecode(fuel) as Map<String, Object?>;
    final rows = [
      ...body['data']! as List<Object?>,
      {'startTime': 'soon', 'fuelType': 'WIND', 'generation': 1},
      {'startTime': '2026-12-28T17:00:00Z', 'fuelType': 'WIND'},
      {
        'startTime': '2026-12-28T18:00:00Z',
        'fuelType': 'WIND',
        'generation': 99999,
      },
    ];
    final history = expectHistory(
      await repository(
        (request) async => http.Response(
          request.url.path.endsWith('FUELHH')
              ? jsonEncode({'data': rows})
              : demand,
          200,
        ),
      ).latest(),
    );
    expect(history.latest.wind, 16850);
  });

  test('uses the saved reading when Elexon is unreachable', () async {
    final live = expectHistory(await repository(online).latest());
    for (final response in [
      http.Response('', 500),
      http.Response('<html>', 200),
      http.Response('{"data":[]}', 200),
    ]) {
      final saved = expectHistory(
        await repository((_) async => response).latest(),
      );
      expect(saved.saved, isTrue);
      expect(saved.snapshots, live.snapshots);
      expect(saved.fetchedAt, live.fetchedAt);
    }
  });

  test('reports why it failed when nothing is saved', () async {
    Future<Failure?> failure(
      Future<http.Response> Function(http.Request) handler,
    ) async => (await repository(handler).latest()).getLeft().toNullable();

    expect(
      await failure((_) async => throw http.ClientException('offline')),
      isA<ServiceUnavailable>(),
    );
    expect(
      await failure((_) async => http.Response('{"data":[]}', 200)),
      isA<UnexpectedResponse>(),
    );
  });

  test('an unreadable saved copy is ignored', () async {
    device.texts['overview.generation'] =
        '{"fetchedAt":"2026-12-28T17:40:00Z","snapshots":[{"start":1}]}';
    final result = await repository((_) async => http.Response('', 500))
        .latest();
    expect(result.isLeft(), isTrue);
  });

  group('a week of readings', () {
    final firstDay = DateTime.utc(2026, 12, 21);

    /// Every half hour that Elexon would have published by [now].
    Future<http.Response> week(http.Request request, DateTime now) async {
      final query = request.url.queryParameters;
      final from = switch (query['from']) {
        final time? => DateTime.parse(time),
        null => ukMidnight(
          DateTime.parse('${query['settlementDateFrom']}T00:00:00Z'),
        ),
      };
      Map<String, Object?> row(String start) =>
          switch (request.url.pathSegments.last) {
            'FUELHH' => {
              'startTime': start,
              'fuelType': 'WIND',
              'generation': 9000,
            },
            'outturn' => {'startTime': start, 'initialDemandOutturn': 30000},
            _ => {
              'startTime': start,
              'dataProvider': 'APXMIDP',
              'price': 50,
              'volume': 900,
            },
          };
      final rows = [
        for (
          var start = from;
          start.isBefore(now.subtract(const Duration(minutes: 30)));
          start = start.add(const Duration(minutes: 30))
        )
          row(start.toIso8601String()),
      ];
      return http.Response(
        jsonEncode(query.containsKey('from') ? rows : {'data': rows}),
        200,
      );
    }

    /// Loads at [at] and returns the first date asked of each feed.
    Future<(GenerationHistory, Set<String>)> load(
      DateTime at, {
      bool pricesOnline = true,
    }) async {
      final asked = <String>{};
      final history = expectHistory(
        await repository((request) async {
          final query = request.url.queryParameters;
          asked.add(
            (query['from'] ?? query['settlementDateFrom']!).substring(0, 10),
          );
          return !pricesOnline && request.url.path.contains('MID')
              ? http.Response('', 503)
              : week(request, at);
        }, at: at).latest(),
      );
      return (history, asked);
    }

    void expectNoGaps(GenerationHistory history) {
      for (final (index, snapshot) in history.snapshots.indexed) {
        expect(
          snapshot.start,
          history.snapshots.first.start.add(Duration(minutes: 30 * index)),
        );
        expect(snapshot.demand, 30000);
        expect(snapshot.price, 50);
      }
    }

    test('loads seven full days and today, then only the newest', () async {
      final (first, askedFirst) = await load(now);
      expect(first.snapshots.first.start, firstDay);
      expect(first.latest.start, DateTime.utc(2026, 12, 28, 17));
      expectNoGaps(first);
      expect(askedFirst, {'2026-12-21'});

      final (second, askedSecond) = await load(
        now.add(const Duration(minutes: 30)),
      );
      expect(second.snapshots.first.start, firstDay);
      expect(second.latest.start, DateTime.utc(2026, 12, 28, 17, 30));
      expectNoGaps(second);
      expect(askedSecond, {'2026-12-27'});
    });

    test('fills the gap after some days away', () async {
      await load(now);
      final (history, _) = await load(now.add(const Duration(days: 3)));
      expect(history.snapshots.first.start, DateTime.utc(2026, 12, 24));
      expect(history.latest.start, DateTime.utc(2026, 12, 31, 17));
      expectNoGaps(history);
    });

    test('keeps known prices while the feed is down', () async {
      await load(now);
      final (history, _) = await load(now, pricesOnline: false);
      expectNoGaps(history);
    });

    test('loads the week again to fill in missing prices', () async {
      final (without, _) = await load(now, pricesOnline: false);
      expect(without.snapshots.every((s) => s.price == null), isTrue);
      final (history, asked) = await load(now);
      expectNoGaps(history);
      expect(asked, {'2026-12-21'});
    });

    test('starts at UK midnight in summer', () async {
      final (history, _) = await load(DateTime.utc(2026, 7, 8, 12, 40));
      expect(history.snapshots.first.start, DateTime.utc(2026, 6, 30, 23));
    });
  });
}
