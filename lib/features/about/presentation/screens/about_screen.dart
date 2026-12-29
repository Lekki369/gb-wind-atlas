import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/infrastructure/providers.dart';
import '../../../../core/presentation/layout/page_body.dart';
import '../../../../core/presentation/theme/app_theme.dart';
import '../../../../core/presentation/widgets/elexon_licence_link.dart';
import '../../../../core/presentation/widgets/note.dart';
import '../../../../core/presentation/widgets/open_meteo_link.dart';
import '../../../../core/presentation/widgets/panel.dart';
import '../../../../core/presentation/widgets/source_link.dart';
import '../../source_code.dart';
import '../widgets/source_list.dart';

/// What the site shows, where its numbers come from and how to read them.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) => const PageBody(
    children: [
      _Introduction(),
      Panel(
        title: 'Where each number comes from',
        subtitle: 'Each link opens the place where you can check it.',
        child: SourceList(),
      ),
      Panel(title: 'How to read the numbers', child: _Notes(_readingNotes)),
      Panel(title: 'How the site works', child: _Notes(_siteNotes)),
      _Credits(),
    ],
  );
}

const _readingNotes = [
  Note(
    'Share of generation',
    'Wind as a share of everything generated in Great Britain. Imports are left '
        'out, and storage counts only while it is generating.',
  ),
  Note(
    'Grid demand',
    'What the national grid had to supply. Small wind farms and solar panels '
        'feed local networks instead. They lower this figure and are missing '
        'from the wind total. Exports and storage are left out.',
  ),
  Note(
    'Planned output',
    'What each operator told the grid its wind farm would make. It is not a '
        'measurement, and the grid can ask a farm to make less.',
  ),
  Note(
    'Wind and air pressure',
    'These come from a weather model, not from instruments. The average wind '
        'counts each farm by its capacity.',
  ),
  Note(
    'Our forecast',
    'A model learned from past output how much power wind farms make at each '
        'wind speed. It turns the weather forecast into megawatts. The Forecast '
        'page shows how close it has been, next to the official forecast.',
  ),
  Note(
    'El Niño and Britain',
    'The link between El Niño and British wind is weak. The El Niño page shows '
        'the evidence. Nothing here means that El Niño caused today’s wind.',
  ),
];

const _siteNotes = [
  Note(
    'When a source is down',
    'The site shows the newest copy that it has, with its time, and says “Could '
        'not update”. The copy is from your last visit or from a backup that is '
        'made every hour. Planned output has no backup. A number that a source '
        'did not report shows as missing, never as zero.',
  ),
  Note(
    'Your privacy',
    'There are no accounts, adverts, tracking or cookies. Your device keeps '
        'copies of the data so that the site opens faster. It asks Elexon and '
        'Open-Meteo for data directly, so they can see your internet address. So '
        'can GitHub, which hosts the site.',
  ),
];

class _Introduction extends StatelessWidget {
  const _Introduction();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            Semantics(
              header: true,
              child: Text('About GB Wind Atlas', style: text.headlineMedium),
            ),
            Text(
              'This site shows how much electricity the wind is making in Great '
              'Britain, half hour by half hour, and the weather behind it. You '
              'can play back the past week, see tomorrow’s forecast, compare '
              'wind with prices, and follow what El Niño is doing around the '
              'world.',
              style: text.bodyLarge,
            ),
            Text(
              'It covers England, Scotland and Wales. Northern Ireland is left '
              'out because it shares a grid with the Republic of Ireland. Power '
              'is in gigawatts (GW) and megawatts (MW). 1 GW is 1,000 MW.',
              style: text.bodyMedium,
            ),
            Text(
              'It is a personal, non-commercial project. The organisations below '
              'do not run it or endorse it.',
              style: text.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}

/// Notes in two columns when there is room.
class _Notes extends StatelessWidget {
  const _Notes(this.notes);

  final List<Note> notes;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      const gap = 48.0;
      final width = constraints.maxWidth >= 760
          ? (constraints.maxWidth - gap) / 2
          : constraints.maxWidth;
      return Wrap(
        spacing: gap,
        runSpacing: 20,
        children: [
          for (final note in notes) SizedBox(width: width, child: note),
        ],
      );
    },
  );
}

class _Credits extends ConsumerWidget {
  const _Credits();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final style = TextStyle(color: AppColors.of(context).mutedInk);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        Text(
          'The idea comes from StromAtlas, a map of Germany’s electricity by '
          'Hillol Sarker Jogesh. This site does not use its code, map or icons.',
          style: style,
        ),
        Text(
          '${elexonCredit(ref.watch(clockProvider)())} Contains public sector '
          'information licensed under the Open Government Licence v3.0. Turbine '
          'positions © OpenStreetMap contributors, under the Open Database '
          'License. Open-Meteo’s weather data is under CC BY 4.0. Past British '
          'winds were obtained from the NASA Langley Research Center’s '
          'Prediction Of Worldwide Energy Resources (POWER) project, funded '
          'through the NASA Earth Science Division. NOAA’s data and Natural '
          'Earth’s maps are in the public domain.',
          style: style,
        ),
        Wrap(
          spacing: 16,
          children: [
            SourceLink(
              label: 'StromAtlas',
              uri: Uri.https('hillol.de', '/stromatlas/'),
            ),
            const ElexonLicenceLink(),
            SourceLink(
              label: 'Open Government Licence',
              uri: Uri.https(
                'www.nationalarchives.gov.uk',
                '/doc/open-government-licence/version/3/',
              ),
            ),
            SourceLink(
              label: 'Open Database License',
              uri: Uri.https('opendatacommons.org', '/licenses/odbl/1-0/'),
            ),
            const OpenMeteoLink(),
            SourceLink(
              label: 'CC BY 4.0',
              uri: Uri.https('creativecommons.org', '/licenses/by/4.0/'),
            ),
            if (sourceCode case final code?) ...[
              SourceLink(label: 'Source code', uri: code),
              SourceLink(
                label: 'Report a mistake',
                uri: Uri.parse('$code/issues'),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
