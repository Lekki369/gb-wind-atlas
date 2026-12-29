import 'package:material_ui/material_ui.dart';

import 'source_link.dart';

/// The credit that Elexon asks for, which names the current year.
String elexonCredit(DateTime now) =>
    'Contains BMRS data © Elexon Limited copyright and database right '
    '${now.year}.';

/// Elexon asks for this link wherever its data is shown.
class ElexonLicenceLink extends StatelessWidget {
  const ElexonLicenceLink({super.key});

  @override
  Widget build(BuildContext context) => SourceLink(
    label: 'Elexon data licence',
    uri: Uri.https(
      'www.elexon.co.uk',
      '/bsc/data/balancing-mechanism-reporting-agent/'
          'copyright-licence-bmrs-data/',
    ),
  );
}
