import 'package:flutter_test/flutter_test.dart';
import 'package:gb_wind_atlas/features/overview/domain/models/fuel.dart';
import 'package:gb_wind_atlas/features/overview/domain/models/generation_snapshot.dart';

import '../support/generation_samples.dart';

void main() {
  GenerationSnapshot snapshot(Map<String, int> megawatts) => GenerationSnapshot(
    start: DateTime.utc(2026, 12, 28, 17),
    megawatts: megawatts,
  );

  test('combines gas types and computes the wind share', () {
    final result = snapshot(sampleMegawatts);
    expect(result.outputOf(Fuel.gas), 5700);
    expect(result.totalGeneration, 20000);
    expect(result.windShare, 0.5);
  });

  test('imports are positive and exports are negative', () {
    expect(snapshot(sampleMegawatts).netImports, 1000);
  });

  test('a missing type gives no total or share, and a reported zero does', () {
    final missing = snapshot({...sampleMegawatts}..remove('NUCLEAR'));
    expect(missing.outputOf(Fuel.nuclear), isNull);
    expect(missing.totalGeneration, isNull);
    expect(missing.windShare, isNull);
    expect(missing.wind, 10000);
    expect(snapshot(sampleMegawatts).outputOf(Fuel.coal), 0);
  });

  test('a missing link gives no net import figure', () {
    expect(snapshot({...sampleMegawatts}..remove('INTFR')).netImports, isNull);
  });

  test('charging storage does not reduce total generation', () {
    final charging = snapshot({...sampleMegawatts, 'PS': -900});
    expect(charging.outputOf(Fuel.pumpedStorage), -900);
    expect(charging.totalGeneration, 19000);
  });
}
