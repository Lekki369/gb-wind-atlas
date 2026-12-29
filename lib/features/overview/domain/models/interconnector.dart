import 'package:latlong2/latlong.dart';

/// The power cables to other grids. Elexon reports imports as positive.
enum Interconnector {
  ifa('INTFR', 'IFA', 'France', LatLng(51.105, 0.976), LatLng(50.903, 1.783)),
  ifa2(
    'INTIFA2',
    'IFA2',
    'France',
    LatLng(50.818, -1.194),
    LatLng(49.110, -0.262),
  ),
  elecLink(
    'INTELEC',
    'ElecLink',
    'France',
    LatLng(51.098, 1.145),
    LatLng(50.920, 1.780),
  ),
  nemoLink(
    'INTNEM',
    'Nemo Link',
    'Belgium',
    LatLng(51.310, 1.347),
    LatLng(51.265, 3.210),
  ),
  britNed(
    'INTNED',
    'BritNed',
    'Netherlands',
    LatLng(51.440, 0.716),
    LatLng(51.957, 4.021),
  ),
  vikingLink(
    'INTVKL',
    'Viking Link',
    'Denmark',
    LatLng(52.931, -0.221),
    LatLng(55.505, 9.168),
  ),
  northSeaLink(
    'INTNSL',
    'North Sea Link',
    'Norway',
    LatLng(55.141, -1.531),
    LatLng(59.529, 6.655),
  ),
  eastWest(
    'INTEW',
    'East–West',
    'Ireland',
    LatLng(53.232, -3.033),
    LatLng(53.471, -6.568),
  ),
  greenlink(
    'INTGRNL',
    'Greenlink',
    'Ireland',
    LatLng(51.682, -4.989),
    LatLng(52.282, -6.992),
  ),
  moyle(
    'INTIRL',
    'Moyle',
    'Northern Ireland',
    LatLng(55.070, -4.981),
    LatLng(54.843, -5.770),
  );

  const Interconnector(
    this.code,
    this.label,
    this.country,
    this.britishEnd,
    this.farEnd,
  );

  final String code;
  final String label;
  final String country;

  /// Converter stations. The route between them is not published here.
  final LatLng britishEnd;
  final LatLng farEnd;
}
