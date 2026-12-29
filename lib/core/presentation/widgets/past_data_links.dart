import 'package:material_ui/material_ui.dart';

import 'source_link.dart';

/// The credit that the National Energy System Operator asks for, word for word.
const nesoCredit = 'Supported by National Energy SO Open Data.';

/// The credit that Copernicus asks for, which names the current year.
String era5Credit(DateTime now) =>
    'Contains modified Copernicus Climate Change Service information '
    '${now.year}. Neither the European Commission nor ECMWF is responsible for '
    'any use of it.';

class NesoLicenceLink extends StatelessWidget {
  const NesoLicenceLink({super.key});

  @override
  Widget build(BuildContext context) => SourceLink(
    label: 'NESO Open Licence',
    uri: Uri.https('www.neso.energy', '/data-portal/neso-open-licence'),
  );
}

class StromNetzLiveLink extends StatelessWidget {
  const StromNetzLiveLink({super.key});

  @override
  Widget build(BuildContext context) => SourceLink(
    label: 'StromNetz Live',
    uri: Uri.https('stromnetz-live.de', '/'),
  );
}
