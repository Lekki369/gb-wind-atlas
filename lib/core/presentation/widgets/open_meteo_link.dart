import 'package:material_ui/material_ui.dart';

import 'source_link.dart';

/// Open-Meteo asks for this link wherever its data is shown.
class OpenMeteoLink extends StatelessWidget {
  const OpenMeteoLink({this.small = false, super.key});

  /// Short enough for the corner of a map.
  final bool small;

  @override
  Widget build(BuildContext context) => SourceLink(
    label: small ? 'Weather: Open-Meteo' : 'Weather data by Open-Meteo.com',
    uri: Uri.https('open-meteo.com', '/'),
    small: small,
  );
}
