import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gb_wind_atlas/core/infrastructure/bundled_files.dart';
import 'package:gb_wind_atlas/core/infrastructure/json_client.dart';
import 'package:gb_wind_atlas/core/infrastructure/published_files.dart';
import 'package:gb_wind_atlas/features/climate/domain/models/climate_report.dart';
import 'package:gb_wind_atlas/features/climate/domain/models/el_nino_impacts.dart';
import 'package:gb_wind_atlas/features/climate/infrastructure/climate_repository.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final published = File('assets/climate.json')
      .readAsStringSync()
      .replaceFirst(RegExp(r'"weekly":\[\["[\d-]+",[-\d.]+\]'), '"weekly":[');

  ClimateRepository repository([
    Future<http.Response> Function(http.Request)? handler,
  ]) => ClimateRepository(
    bundled: BundledFiles(rootBundle.loadString),
    published: PublishedFiles(
      JsonClient(
        MockClient(handler ?? (_) async => fail('Nothing should be requested')),
      ),
      handler == null ? null : Uri.parse('https://example.com/data/'),
    ),
  );

  test('the bundled report covers four events on both indices', () async {
    final report = await repository().report();
    expect(report.currentEvent, 2026);
    for (final index in OceanIndex.values) {
      expect(report.events[index]!.keys, [1982, 1997, 2015, 2026]);
      expect(report.events[index]![1997], hasLength(17));
    }
    expect(report.recentNao.abs(), lessThan(4));
  });

  test('every impact has a secure source link and a valid position', () async {
    final impacts = await repository().impacts();
    expect(
      impacts.impacts.map((i) => i.kind).toSet(),
      ImpactKind.values.toSet(),
    );
    for (final impact in impacts.impacts) {
      expect(impact.citation.uri.scheme, 'https', reason: impact.place);
      expect(
        impact.citation.published.isAfter(impacts.reviewed),
        isFalse,
        reason: impact.place,
      );
      expect(impact.latitude, inInclusiveRange(-56, 80));
      expect(impact.longitude, inInclusiveRange(-180, 180));
    }
  });

  test('each British wind average matches its cases', () async {
    final study = await repository().ukWind();
    expect(study.comparisons, hasLength(4));
    for (final row in study.comparisons) {
      final mean =
          row.cases.fold(0.0, (sum, c) => sum + c.percent) / row.cases.length;
      expect(row.mean, closeTo(mean, 0.1), reason: row.label);
    }
  });

  test('prefers the published report', () async {
    final bundled = await repository().report();
    final report = await repository(
      (_) async => http.Response(
        published.replaceFirst('"weekly":[,', '"weekly":['),
        200,
      ),
    ).report();
    expect(report.weekly, hasLength(bundled.weekly.length - 1));
  });

  test('falls back to the bundled report when publishing breaks', () async {
    for (final response in [
      http.Response('', 404),
      http.Response('not json', 200),
      http.Response('{"weekly":[]}', 200),
    ]) {
      final report = await repository((_) async => response).report();
      expect(report.currentEvent, 2026);
    }
  });
}
