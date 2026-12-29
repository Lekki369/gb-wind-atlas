import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:gb_wind_atlas/core/domain/failures/failure.dart';
import 'package:gb_wind_atlas/core/infrastructure/bundled_files.dart';
import 'package:gb_wind_atlas/core/infrastructure/copies.dart';
import 'package:gb_wind_atlas/core/infrastructure/elexon_service.dart';
import 'package:gb_wind_atlas/core/infrastructure/json_client.dart';
import 'package:gb_wind_atlas/core/infrastructure/open_meteo_service.dart';
import 'package:gb_wind_atlas/core/infrastructure/published_files.dart';
import 'package:gb_wind_atlas/features/forecast/domain/models/official_forecast.dart';
import 'package:gb_wind_atlas/features/forecast/infrastructure/forecast_repository.dart';
import 'package:gb_wind_atlas/features/grid_map/domain/models/wind_farm.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';

import '../support/forecast_samples.dart';
import '../support/memory_store.dart';

void main() {
  final opened = DateTime.utc(2026, 12, 28, 17, 40);
  final from = DateTime.utc(2026, 12, 21);
  late MemoryStore device;
  late DateTime now;
  late bool online;
  late List<Uri> requests;

  setUp(() {
    device = MemoryStore();
    now = opened;
    online = true;
    requests = [];
  });

  ForecastRepository repository(http.Response Function(http.Request) answer) {
    final json = JsonClient(
      MockClient((request) async {
        requests.add(request.url);
        return online ? answer(request) : http.Response('', 503);
      }),
    );
    return ForecastRepository(
      bundled: BundledFiles(rootBundle.loadString),
      copies: Copies(store: device, published: PublishedFiles(json, null)),
      elexon: ElexonService(json),
      openMeteo: OpenMeteoService(json),
      now: () => now,
    );
  }

  T value<T>(Either<Failure, T> result) =>
      result.getOrElse((failure) => fail('Unexpected ${failure.code}'));

  group('official forecast', () {
    /// Each forecast gives the day and hour it was published, such as 2718.
    http.Response numbered(http.Request request) => sampleOfficial(
      request,
      (published, _) => published.day * 100 + published.hour,
    );

    test('picks the last one out by the time our weather was', () async {
      final forecast = value(await repository(numbered).official(from));
      // The weather for 17:00 started at 12:00 the day before, and was out by
      // 19:00. The weather for 18:00 was out by 01:00 on the day.
      expect(
        dayAheadDeadline(DateTime.utc(2026, 12, 28, 17)),
        DateTime.utc(2026, 12, 27, 19),
      );
      expect(forecast.dayAhead[DateTime.utc(2026, 12, 28, 17)], 2718);
      expect(forecast.dayAhead[DateTime.utc(2026, 12, 28, 18)], 2722);
      expect(forecast.newest[DateTime.utc(2026, 12, 28, 18)], 2815);
      expect(forecast.newest[DateTime.utc(2026, 12, 29, 23)], 2815);
    });

    test('covers every hour of the replay', () async {
      final forecast = value(await repository(numbered).official(from));
      for (
        var hour = from;
        hour.isBefore(opened);
        hour = hour.add(const Duration(hours: 1))
      ) {
        expect(forecast.dayAhead, contains(hour));
      }
      expect(forecast.dayAhead.keys.any((h) => h.isBefore(from)), isFalse);
    });

    test('an empty answer is a failure', () async {
      final result = await repository((_) => http.Response('[]', 200))
          .official(from);
      expect(result.getLeft().toNullable(), isA<UnexpectedResponse>());
    });

    test('keeps a copy for half an hour, and when Elexon is down', () async {
      online = false;
      final failed = await repository(numbered).official(from);
      expect(failed.getLeft().toNullable(), isA<ServiceUnavailable>());

      online = true;
      final before = value(await repository(numbered).official(from));
      now = opened.add(const Duration(minutes: 29));
      final after = value(await repository(numbered).official(from));
      expect(requests, hasLength(2));
      expect(after.dayAhead, before.dayAhead);
      expect(after.newest, before.newest);

      online = false;
      now = opened.add(const Duration(hours: 5));
      final offline = value(await repository(numbered).official(from));
      expect(offline.fetchedAt, opened);
      expect(requests, hasLength(3));
    });
  });

  group('turned-down power', () {
    /// Two units turned down by 10 and 15 MWh at 09:00 every day.
    http.Response volumes(http.Request request) {
      final start = '${request.url.pathSegments.last}T09:00:00Z';
      return http.Response(
        jsonEncode({
          'data': [
            {'startTime': start, 'totalVolumeAccepted': -10},
            {'startTime': start, 'totalVolumeAccepted': -15.0},
            {'startTime': start, 'totalVolumeAccepted': null},
          ],
        }),
        200,
      );
    }

    const units = ['T_ONE-1', 'T_TWO-1'];
    final nine = DateTime.utc(2026, 12, 28, 9);

    test('adds the units up and turns MWh into MW', () async {
      final down = value(await repository(volumes).turnedDown(units, from));
      expect(down.during(nine), 50);
      expect(down.during(nine.add(const Duration(minutes: 30))), 0);
      expect(down.during(from.subtract(const Duration(minutes: 30))), isNull);
      expect(requests, hasLength(8));
      expect(requests.first.path, endsWith('/bid/2026-12-21'));
      expect(requests.last.path, endsWith('/bid/2026-12-28'));
      expect(requests.first.queryParametersAll['bmUnit'], units);
    });

    test('the newest half hours are unknown until they are reported', () async {
      // At 17:40, instructions up to 16:55 should have appeared.
      final quiet = value(await repository(volumes).turnedDown(units, from));
      expect(quiet.through, DateTime.utc(2026, 12, 28, 16, 30));
      expect(quiet.during(DateTime.utc(2026, 12, 28, 16)), 0);
      expect(quiet.during(DateTime.utc(2026, 12, 28, 16, 30)), isNull);

      now = nine.add(const Duration(minutes: 40));
      final reported = value(await repository(volumes).turnedDown(units, from));
      expect(reported.through, quiet.through, reason: 'the saved copy');
      device.texts.clear();
      final early = value(await repository(volumes).turnedDown(units, from));
      expect(early.through, nine.add(const Duration(minutes: 30)));
      expect(early.during(nine), 50);
    });

    test('afterwards asks only for the days it is missing', () async {
      await repository(volumes).turnedDown(units, from);
      requests.clear();
      now = opened.add(const Duration(minutes: 31));
      await repository(volumes).turnedDown(units, from);
      expect(requests.single.path, endsWith('/bid/2026-12-28'));

      requests.clear();
      now = DateTime.utc(2026, 12, 29, 10);
      final next = DateTime.utc(2026, 12, 22);
      final down = value(await repository(volumes).turnedDown(units, next));
      expect(requests.map((url) => url.pathSegments.last), [
        '2026-12-28',
        '2026-12-29',
      ]);
      expect(down.megawatts, hasLength(8));
      expect(down.during(DateTime.utc(2026, 12, 22, 9)), 50);
      expect(down.during(DateTime.utc(2026, 12, 21, 9)), isNull);
    });

    test('asks for UK dates in summer', () async {
      now = DateTime.utc(2026, 7, 1, 23, 10);
      await repository(volumes)
          .turnedDown(units, DateTime.utc(2026, 6, 30, 23));
      expect(requests.map((url) => url.pathSegments.last), [
        '2026-07-01',
        '2026-07-02',
      ]);
    });

    test('losing one day loses none of the saved ones', () async {
      await repository(volumes).turnedDown(units, from);
      online = false;
      now = opened.add(const Duration(hours: 2));
      final down = value(await repository(volumes).turnedDown(units, from));
      expect(down.during(nine), 50);
      expect(down.during(DateTime.utc(2026, 12, 28, 17)), isNull);
    });
  });

  group('day-ahead wind', () {
    WindFarm farm(String id) => WindFarm(
      id: id,
      name: id,
      position: const LatLng(54, 0),
      offshore: true,
      capacity: 100,
      turbines: 10,
      opened: 2020,
      units: const [],
    );
    final farms = [farm('west'), farm('east')];
    http.Response wind(http.Request request) => sampleDayAheadWind(
      request,
      (place, hour) => (place * 100 + hour.hour) / 100,
    );

    test('covers the replay and the hours just before it', () async {
      final speeds = value(await repository(wind).dayAheadWind(farms, from));
      final query = requests.single.queryParameters;
      expect(requests.single.host, 'previous-runs-api.open-meteo.com');
      expect(query['start_date'], '2026-12-20');
      expect(query['end_date'], '2026-12-29');
      expect(speeds[DateTime.utc(2026, 12, 20, 22)], [0.22, 1.22]);
      expect(speeds[DateTime.utc(2026, 12, 28, 19)], [0.19, 1.19]);
    });

    test('leaves out hours whose weather run is not out', () async {
      final speeds = value(await repository(wind).dayAheadWind(farms, from));
      // The run for 06:00 to 11:00 on 29 December was out by 13:00 today, and
      // the next one will be out by 19:00.
      expect(speeds.keys.last, DateTime.utc(2026, 12, 29, 11));
    });

    test('an hour without wind at every farm is absent', () async {
      final speeds = value(
        await repository(
          (request) => sampleDayAheadWind(
            request,
            (place, hour) => place == 1 && hour.hour == 5 ? null : 8,
          ),
        ).dayAheadWind(farms, from),
      );
      expect(speeds, isNot(contains(DateTime.utc(2026, 12, 28, 5))));
      expect(speeds[DateTime.utc(2026, 12, 28, 6)], [8, 8]);
    });

    test('keeps a copy until it runs short', () async {
      final before = value(await repository(wind).dayAheadWind(farms, from));
      now = DateTime.utc(2026, 12, 29, 8, 59);
      final after = value(await repository(wind).dayAheadWind(farms, from));
      expect(requests, hasLength(1));
      expect(after, before);

      now = DateTime.utc(2026, 12, 29, 9);
      await repository(wind).dayAheadWind(farms, from);
      expect(requests, hasLength(2));
    });

    test('a copy for other farms is never used', () async {
      await repository(wind).dayAheadWind(farms, from);
      online = false;
      final speeds = value(
        await repository(wind).dayAheadWind([farm('new')], from),
      );
      expect(speeds, isEmpty);
    });
  });
}
