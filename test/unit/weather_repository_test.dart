import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gb_wind_atlas/core/domain/failures/failure.dart';
import 'package:gb_wind_atlas/core/domain/uk_time.dart';
import 'package:gb_wind_atlas/core/infrastructure/copies.dart';
import 'package:gb_wind_atlas/core/infrastructure/json_client.dart';
import 'package:gb_wind_atlas/core/infrastructure/open_meteo_service.dart';
import 'package:gb_wind_atlas/core/infrastructure/published_files.dart';
import 'package:gb_wind_atlas/features/grid_map/domain/models/weather_grid.dart';
import 'package:gb_wind_atlas/features/grid_map/domain/models/weather_history.dart';
import 'package:gb_wind_atlas/features/grid_map/domain/models/wind.dart';
import 'package:gb_wind_atlas/features/grid_map/domain/models/wind_farm.dart';
import 'package:gb_wind_atlas/features/grid_map/infrastructure/weather_repository.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';

import '../support/memory_store.dart';
import '../support/weather_samples.dart';

void main() {
  final opened = DateTime.utc(2026, 12, 28, 17, 40);
  final gridSize = GridShape.live.points.length;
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

  WindFarm farm(String id, LatLng position) => WindFarm(
    id: id,
    name: id,
    position: position,
    offshore: true,
    capacity: 100,
    turbines: 10,
    opened: 2020,
    units: const [],
  );
  final farms = [
    farm('west', const LatLng(54, -3.5)),
    farm('east', const LatLng(53.9, 1.7)),
  ];

  /// Every value shows which place and hour it belongs to.
  ({num? speed, num? from, num? pressure}) numbered(int place, DateTime hour) =>
      (speed: place + hour.hour / 100, from: place, pressure: 900 + place);

  WeatherRepository repository([
    ({num? speed, num? from, num? pressure}) Function(int, DateTime)? weather,
  ]) {
    final json = JsonClient(
      MockClient((request) async {
        requests.add(request.url);
        return online
            ? sampleWeather(request, weather ?? numbered)
            : http.Response('', 503);
      }),
    );
    return WeatherRepository(
      service: OpenMeteoService(json),
      copies: Copies(store: device, published: PublishedFiles(json, null)),
      now: () => now,
    );
  }

  Future<WeatherHistory> load(WeatherRepository repository) async =>
      (await repository.latest(farms))
          .getOrElse((failure) => fail('Unexpected ${failure.code}'));

  test('reads a real Open-Meteo response', () async {
    final body = File('test/fixtures/open_meteo.json').readAsBytesSync();
    final service = OpenMeteoService(
      JsonClient(MockClient((_) async => http.Response.bytes(body, 200))),
    );
    Future<List<HourlyWeather>> fetch(List<LatLng> places) =>
        service.fetchHourly(places: places, from: opened, to: opened);

    final weather = await fetch(const [LatLng(54, 0), LatLng(53.922, 1.69)]);
    expect(weather, hasLength(2));
    expect(weather.last.windSpeed, hasLength(24));
    expect(weather.last.windSpeed.first, 15.76);
    expect(weather.last.windFrom.first, 261);
    expect(weather.last.pressure.first, 1011.6);
    await expectLater(fetch(const [LatLng(54, 0)]), throwsFormatException);
  });

  test('asks once for the replay, at every grid point and wind farm', () async {
    final weather = await load(repository());
    final query = requests.single.queryParameters;
    expect(query['start_date'], '2026-12-20');
    expect(query['end_date'], '2026-12-29');
    expect(query['latitude']!.split(','), hasLength(gridSize + 2));
    expect(query['longitude'], endsWith('-3.5,1.7'));

    // 17:30 to 18:00 takes the weather at 18:00.
    final hour = weather.during(DateTime.utc(2026, 12, 28, 17, 30))!;
    expect(hour.farmWinds, {
      'west': Wind(speed: gridSize + 0.18, from: gridSize.toDouble()),
      'east': Wind(speed: gridSize + 1.18, from: gridSize + 1),
    });
    expect(hour.grid!.winds[7], const Wind(speed: 7.18, from: 7));
    expect(hour.grid!.pressures[7], 907);
  });

  test('covers the first half hour of a summer replay', () async {
    now = DateTime.utc(2026, 7, 1, 23, 10);
    final first = ukMidnight(toUkTime(now).subtract(const Duration(days: 7)));
    expect(first, DateTime.utc(2026, 6, 24, 23));
    expect((await load(repository())).during(first), isNotNull);
  });

  test('reuses a recent copy, also after a restart', () async {
    final before = await load(repository());
    now = opened.add(const Duration(hours: 2, minutes: 59));
    final after = await load(repository());
    expect(requests, hasLength(1));
    expect(after.fetchedAt, opened);
    final start = DateTime.utc(2026, 12, 21, 3);
    expect(after.during(start)!.farmWinds, before.during(start)!.farmWinds);
    expect(
      after.during(start)!.grid!.pressures,
      before.during(start)!.grid!.pressures,
    );

    now = opened.add(const Duration(hours: 3));
    expect((await load(repository())).fetchedAt, now);
    expect(requests, hasLength(2));
  });

  test('keeps the saved copy when Open-Meteo is down', () async {
    online = false;
    final failed = await repository().latest(farms);
    expect(failed.getLeft().toNullable(), isA<ServiceUnavailable>());

    online = true;
    await load(repository());
    online = false;
    now = opened.add(const Duration(hours: 5));
    expect((await load(repository())).fetchedAt, opened);
  });

  test('ignores a copy for different wind farms', () async {
    await load(repository());
    await repository().latest([farm('new', const LatLng(55, 2))]);
    expect(requests, hasLength(2));
  });

  test('names the places the same way in a browser and in the tool', () async {
    await load(repository());
    final copy = jsonDecode(device.texts['grid_map.weather']!);
    expect(copy['places'], startsWith('46.500,-20.000 46.500,-17.500 '));
  });

  test('a missing value never becomes zero', () async {
    final weather = await load(
      repository((place, hour) {
        final value = numbered(place, hour);
        return switch ((place - gridSize, hour.hour)) {
          (0, 10) => (speed: null, from: value.from, pressure: value.pressure),
          (< 0, 11) => (speed: value.speed, from: value.from, pressure: null),
          _ => value,
        };
      }),
    );
    final ten = weather.during(DateTime.utc(2026, 12, 28, 10))!;
    expect(ten.farmWinds.keys, ['east']);
    expect(ten.grid, isNotNull);
    final eleven = weather.during(DateTime.utc(2026, 12, 28, 11))!;
    expect(eleven.farmWinds.keys, ['west', 'east']);
    expect(eleven.grid, isNull);
  });
}
