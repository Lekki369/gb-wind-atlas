import 'package:gb_wind_atlas/features/overview/domain/models/interconnector.dart';

/// 20 GW of generation, half of it wind, and 1 GW of net imports.
final sampleMegawatts = {
  'WIND': 10000,
  'CCGT': 5600,
  'OCGT': 100,
  'NUCLEAR': 2500,
  'BIOMASS': 500,
  'NPSHYD': 200,
  'PS': 1000,
  'COAL': 0,
  'OIL': 0,
  'OTHER': 100,
  for (final cable in Interconnector.values) cable.code: 0,
  'INTFR': 1500,
  'INTIRL': -500,
};
