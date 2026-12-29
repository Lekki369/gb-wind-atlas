import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:gb_wind_atlas/core/domain/failures/failure.dart';
import 'package:gb_wind_atlas/core/infrastructure/bundled_files.dart';
import 'package:gb_wind_atlas/core/infrastructure/copies.dart';
import 'package:gb_wind_atlas/core/infrastructure/elexon_service.dart';
import 'package:gb_wind_atlas/core/infrastructure/json_client.dart';
import 'package:gb_wind_atlas/core/infrastructure/open_meteo_service.dart';
import 'package:gb_wind_atlas/core/infrastructure/published_files.dart';
import 'package:gb_wind_atlas/features/forecast/infrastructure/forecast_repository.dart';
import 'package:gb_wind_atlas/features/grid_map/infrastructure/grid_map_repository.dart';
import 'package:gb_wind_atlas/features/grid_map/infrastructure/weather_repository.dart';
import 'package:gb_wind_atlas/features/overview/infrastructure/generation_repository.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../tool/build_backup.dart';
import '../support/forecast_samples.dart';
import '../support/memory_store.dart';
import '../support/weather_samples.dart';

void main() {
  final made = DateTime.utc(2026, 12, 28, 17, 40);
  late Directory folder;
  late Set<String> down;

  /// What is on the site before a run.
  late Map<String, String> live;

  setUp(() {
    live = {};
    folder = Directory.systemTemp.createTempSync('backup');
    down = {};
  });
  tearDown(() => folder.deleteSync(recursive: true));

  String fixture(String name) =>
      File('test/fixtures/$name.json').readAsStringSync();

  Future<http.Response> sources(http.Request request) async {
    final url = request.url;
    if (down.any(url.host.contains)) return http.Response('', 503);
    return switch ((url.host, url.pathSegments)) {
      ('example.com', [_, final name]) => http.Response(
        live[name] ?? '',
        live.containsKey(name) ? 200 : 404,
      ),
      ('api.open-meteo.com', _) => sampleWeather(
        request,
        (_, _) => (speed: 8, from: 270, pressure: 1010),
      ),
      ('previous-runs-api.open-meteo.com', _) => sampleDayAheadWind(
        request,
        (_, _) => 10,
      ),
      (_, [..., 'WINDFOR', 'stream']) => sampleOfficial(
        request,
        (_, _) => 9000,
      ),
      (_, [..., 'bid', final day]) => http.Response(
        jsonEncode({
          'data': [
            {'startTime': '${day}T16:00:00Z', 'totalVolumeAccepted': -500},
          ],
        }),
        200,
      ),
      (_, [..., 'FUELHH']) => http.Response(fixture('fuelhh'), 200),
      (_, [..., 'MID', 'stream']) => http.Response(
        fixture('market_index'),
        200,
      ),
      _ => http.Response(fixture('demand'), 200),
    };
  }

  Future<void> run({DateTime? at, Uri? live}) => buildBackup(
    folder: folder,
    live: live,
    json: JsonClient(MockClient(sources)),
    now: () => at ?? made,
  );

  Map<String, String> files() => {
    for (final file in folder.listSync().whereType<File>())
      file.uri.pathSegments.last: file.readAsStringSync(),
  };

  test('a first visit can use every copy when all sources are down', () async {
    await run();
    final json = JsonClient(
      MockClient(
        (request) async => request.url.host == 'example.com'
            ? http.Response(files()[request.url.pathSegments.last]!, 200)
            : http.Response('', 503),
      ),
    );
    final copies = Copies(
      store: MemoryStore(),
      published: PublishedFiles(json, Uri.parse('https://example.com/data/')),
    );
    final bundled = BundledFiles((path) => File(path).readAsString());
    final elexon = ElexonService(json);
    final openMeteo = OpenMeteoService(json);
    DateTime now() => made.add(const Duration(hours: 1));
    T value<T>(Either<Failure, T> result) =>
        result.getOrElse((failure) => fail('Unexpected ${failure.code}'));

    final history = value(
      await GenerationRepository(
        service: elexon,
        copies: copies,
        now: now,
      ).latest(),
    );
    expect(history.saved, isTrue);
    expect(history.fetchedAt, made);
    expect(history.latest.wind, 16850);

    final farms = await GridMapRepository(
      bundled: bundled,
      service: elexon,
    ).windFarms();
    final weather = value(
      await WeatherRepository(
        service: openMeteo,
        copies: copies,
        now: now,
      ).latest(farms),
    );
    final hour = weather.during(history.latest.start)!;
    expect(hour.grid, isNotNull);
    expect(hour.farmWinds, hasLength(farms.length));

    final forecasts = ForecastRepository(
      bundled: bundled,
      copies: copies,
      elexon: elexon,
      openMeteo: openMeteo,
      now: now,
    );
    final start = history.snapshots.first.start;
    final official = value(await forecasts.official(start));
    expect(official.newest[DateTime.utc(2026, 12, 29, 12)], 9000);
    final wind = value(await forecasts.dayAheadWind(farms, start));
    expect(wind[start], List.filled(farms.length, 10));
    final units = ['T_ONE-1'];
    final turnedDown = value(await forecasts.turnedDown(units, start));
    expect(turnedDown.during(DateTime.utc(2026, 12, 28, 16)), 1000);
  });

  test('a copy stays when its source is down', () async {
    await run();
    final before = files();
    expect(before, hasLength(5));
    down = {'elexon', 'open-meteo'};
    await run(at: made.add(const Duration(hours: 12)));
    expect(files(), before);
  });

  test('starts from the copies that are live', () async {
    await run();
    live = files();
    for (final file in folder.listSync()) {
      file.deleteSync();
    }
    down = {'open-meteo'};
    final later = made.add(const Duration(hours: 5));
    await run(at: later, live: Uri.parse('https://example.com/data/'));
    final after = files();
    expect(after.keys.toSet(), live.keys.toSet());
    expect(after['grid_map.weather.json'], live['grid_map.weather.json']);
    expect(
      jsonDecode(after['overview.generation.json']!),
      containsPair('fetchedAt', later.toIso8601String()),
    );
  });

  test('stops quietly when nothing has ever loaded', () async {
    down = {'elexon', 'open-meteo'};
    await run();
    expect(files(), isEmpty);
  });
}
