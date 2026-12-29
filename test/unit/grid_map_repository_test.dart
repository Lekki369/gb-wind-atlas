import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gb_wind_atlas/core/infrastructure/bundled_files.dart';
import 'package:gb_wind_atlas/core/infrastructure/elexon_service.dart';
import 'package:gb_wind_atlas/core/infrastructure/json_client.dart';
import 'package:gb_wind_atlas/features/grid_map/domain/models/wind_farm.dart';
import 'package:gb_wind_atlas/features/grid_map/infrastructure/grid_map_repository.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final day = DateTime.utc(2026, 12, 28);

  GridMapRepository repository([List<Object?> rows = const []]) =>
      GridMapRepository(
        bundled: BundledFiles(rootBundle.loadString),
        service: ElexonService(
          JsonClient(
            MockClient((_) async => http.Response(jsonEncode(rows), 200)),
          ),
        ),
      );

  test('every wind farm stands among mapped turbines', () async {
    final farms = await repository().windFarms();
    final turbines = await repository().turbines();
    const distance = Distance();
    expect(farms.length, greaterThan(50));
    expect(farms.map((f) => f.id).toSet(), hasLength(farms.length));
    final units = farms.expand((f) => f.units).toList();
    expect(units.toSet(), hasLength(units.length));
    for (final farm in farms) {
      expect(farm.capacity, greaterThanOrEqualTo(100), reason: farm.name);
      final near = turbines.where((t) => distance(farm.position, t) < 5000);
      expect(near.length, greaterThanOrEqualTo(5), reason: farm.name);
    }
  });

  test('the map has Great Britain and its neighbours', () async {
    final land = await repository().land();
    expect(land.greatBritain, isNotEmpty);
    expect(land.elsewhere, isNotEmpty);
  });

  group('planned output', () {
    const farm = WindFarm(
      id: 'two-parts',
      name: 'Two parts',
      position: LatLng(54, 0),
      offshore: true,
      capacity: 200,
      turbines: 20,
      opened: 2020,
      units: ['A', 'B'],
    );
    Map<String, Object?> level(
      String unit,
      String from,
      String to,
      num start,
      num end,
    ) => {
      'bmUnit': unit,
      'timeFrom': '2026-12-28T$from:00Z',
      'timeTo': '2026-12-28T$to:00Z',
      'levelFrom': start,
      'levelTo': end,
    };

    test('averages changes within a half hour and adds the parts', () async {
      final plan = await repository([
        level('A', '10:00', '10:15', 100, 100),
        level('A', '10:15', '10:30', 100, 0),
        level('B', '10:00', '10:30', 50, 50),
      ]).plannedOutput(day, [farm]);
      expect(plan['two-parts'], {DateTime.utc(2026, 12, 28, 10): 125.0});
    });

    test('is absent when a part or some minutes are missing', () async {
      final plan = await repository([
        level('A', '10:00', '10:30', 100, 100),
        level('A', '11:00', '11:30', 100, 100),
        level('B', '11:00', '11:29', 50, 50),
      ]).plannedOutput(day, [farm]);
      expect(plan['two-parts'], isEmpty);
    });

    test('a plan of zero is kept', () async {
      final plan = await repository([
        level('A', '10:00', '10:30', 0, 0),
        level('B', '10:00', '10:30', 0, 0),
      ]).plannedOutput(day, [farm]);
      expect(plan['two-parts'], {DateTime.utc(2026, 12, 28, 10): 0.0});
    });
  });
}
