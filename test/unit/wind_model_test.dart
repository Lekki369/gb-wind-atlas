import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gb_wind_atlas/core/infrastructure/bundled_files.dart';
import 'package:gb_wind_atlas/core/infrastructure/copies.dart';
import 'package:gb_wind_atlas/core/infrastructure/elexon_service.dart';
import 'package:gb_wind_atlas/core/infrastructure/json_client.dart';
import 'package:gb_wind_atlas/core/infrastructure/open_meteo_service.dart';
import 'package:gb_wind_atlas/core/infrastructure/published_files.dart';
import 'package:gb_wind_atlas/features/forecast/domain/models/wind_model.dart';
import 'package:gb_wind_atlas/features/forecast/infrastructure/forecast_repository.dart';
import 'package:gb_wind_atlas/features/grid_map/domain/models/wind_farm.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';

import '../support/forecast_samples.dart';
import '../support/memory_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<WindModel> read([
    Future<http.Response> Function(http.Request)? published,
  ]) {
    final json = JsonClient(
      MockClient(published ?? (_) async => fail('Nothing should be requested')),
    );
    return ForecastRepository(
      bundled: BundledFiles(rootBundle.loadString),
      copies: Copies(
        store: MemoryStore(),
        published: PublishedFiles(
          json,
          published == null ? null : Uri.parse('https://example.com/data/'),
        ),
      ),
      elexon: ElexonService(json),
      openMeteo: OpenMeteoService(json),
      now: DateTime.now,
    ).model();
  }

  WindFarm farm(String id, int capacity, {bool offshore = true}) => WindFarm(
    id: id,
    name: id,
    position: const LatLng(54, 0),
    offshore: offshore,
    capacity: capacity,
    turbines: 10,
    opened: 2020,
    units: const [],
  );

  test('gives the same megawatts as the Python model', () async {
    final check = jsonDecode(
      File('test/fixtures/wind_model_check.json').readAsStringSync(),
    );
    final model = await read(
      (_) async => http.Response(jsonEncode(check['model']), 200),
    );
    final farms = [
      for (final [id as String, capacity as int, offshore as bool, _]
          in (check['farms'] as List).cast<List<Object?>>())
        farm(id, capacity, offshore: offshore),
    ];
    final wind = {
      for (final [hour as String, speeds as List<Object?>]
          in (check['wind'] as List).cast<List<Object?>>())
        DateTime.parse(hour): [
          for (final speed in speeds.cast<num>()) speed.toDouble(),
        ],
    };
    final expected = (check['expected'] as List).cast<List<Object?>>();
    expect(expected, hasLength(5));
    for (final [hour as String, megawatts as num] in expected) {
      expect(
        model.forecast(DateTime.parse(hour), wind, farms),
        closeTo(megawatts, 0.05),
        reason: hour,
      );
    }
  });

  final noon = DateTime.utc(2026, 12, 28, 12);

  test('a farm that is being built counts in part', () {
    final model = sampleModel(unfinished: {'new'}, share: 0.25);
    final farms = [farm('old', 1000), farm('new', 400)];
    // Half power at 10 m/s: 500 + 0.25 x 200.
    final wind = {
      noon: [10.0, 10.0],
    };
    expect(model.forecast(noon, wind, farms), 550);
  });

  test('averages the hours nearby that have wind for every farm', () {
    final model = sampleModel(nearby: 2);
    final wind = {
      noon.subtract(const Duration(hours: 3)): [20.0],
      noon.subtract(const Duration(hours: 1)): [4.0],
      noon: [8.0],
      noon.add(const Duration(hours: 2)): [12.0],
    };
    expect(model.forecast(noon, wind, [farm('one', 1000)]), closeTo(400, 1e-9));
  });

  test('wind beyond the last knot keeps the last output', () {
    final farms = [farm('one', 1000)];
    double? at(double speed) => sampleModel().forecast(noon, {
      noon: [speed],
    }, farms);
    expect(at(0), 0);
    expect(at(20), 1000);
    expect(at(45), 1000);
  });

  test('has no forecast without wind or before the first week', () {
    final farms = [farm('one', 1000)];
    final old = DateTime.utc(2026, 12, 13, 23);
    final model = sampleModel();
    expect(model.forecast(noon, const {}, farms), isNull);
    expect(
      model.forecast(old, {
        old: [10],
      }, farms),
      isNull,
    );
  });

  test('the bundled model is sound and fits the farms on the map', () async {
    final model = await read();
    final map = jsonDecode(File('assets/wind_farms.json').readAsStringSync());
    final farms = (map['farms'] as List).cast<Map<String, Object?>>();
    expect(model.unfinished, {
      for (final farm in farms)
        if (farm['opened'] == null) farm['id'],
    });
    expect(
      model.units,
      containsAll([for (final farm in farms) ...farm['units']! as List]),
    );
    expect(model.weeks.map((week) => week.from.weekday).toSet(), {1});
    for (final week in model.weeks) {
      expect(week.share, inInclusiveRange(0, 1));
      for (final curve in [week.sea, week.land]) {
        expect(curve, hasLength(model.speeds.length));
        expect(curve.every((output) => output >= 0), isTrue);
        final rising = curve.take(curve.length - 1).toList();
        expect(rising, [...rising]..sort());
      }
    }
    final days = model.test.to.difference(model.test.from).inDays;
    expect(days, greaterThanOrEqualTo(30));
  });

  test(
    'a published model replaces the bundled one if it can be read',
    () async {
      final bundled = await read();
      final file = jsonDecode(
        File('assets/wind_model.json').readAsStringSync(),
      );
      (file['models'] as List).last['share'] = 0.9;
      final published = await read(
        (_) async => http.Response(jsonEncode(file), 200),
      );
      expect(published.newest.share, 0.9);

      for (final response in [
        http.Response('', 503),
        http.Response('{"models":[]}', 200),
        http.Response('not JSON', 200),
      ]) {
        final model = await read((_) async => response);
        expect(model.newest.share, bundled.newest.share);
      }
    },
  );
}
