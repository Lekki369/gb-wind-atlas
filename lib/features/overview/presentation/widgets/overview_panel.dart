import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/infrastructure/providers.dart';
import '../../../../core/presentation/theme/app_theme.dart';
import '../../../../core/presentation/widgets/elexon_licence_link.dart';
import '../../../../core/presentation/widgets/open_meteo_link.dart';
import '../../../../core/presentation/widgets/source_link.dart';
import '../../../grid_map/domain/models/wind_farm.dart';
import '../../../grid_map/presentation/widgets/map_key.dart';
import '../../../grid_map/presentation/widgets/wind_farm_list.dart';
import 'cable_flows.dart';
import 'generation_mix.dart';
import 'reading_builder.dart';
import 'system_figures.dart';
import 'wind_headline.dart';

/// The national figures for the half hour on screen.
class OverviewPanel extends StatelessWidget {
  const OverviewPanel({required this.onFarm, super.key});

  final ValueChanged<WindFarm> onFarm;

  @override
  Widget build(BuildContext context) => ReadingBuilder(
    builder: (snapshot) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WindHeadline(snapshot: snapshot),
        const Divider(height: 32),
        SystemFigures(snapshot: snapshot),
        _Section(
          title: 'Generation (GW)',
          child: GenerationMix(snapshot: snapshot),
        ),
        _Section(
          title: 'Cables to other countries',
          child: CableFlows(snapshot: snapshot),
        ),
        const _Section(title: 'On the map', child: MapKey()),
        _Section(
          title: 'Wind farms of 100 MW or more',
          subtitle: 'Wind 100 m up, with planned output and capacity in MW',
          child: WindFarmList(onSelected: onFarm),
        ),
        const Divider(height: 32),
        const _Sources(),
      ],
    ),
  );
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child, this.subtitle});

  final String title;
  final String? subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(height: 32),
        Semantics(
          header: true,
          child: Text(
            title,
            style: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
        if (subtitle case final subtitle?)
          Text(
            subtitle,
            style: text.bodyMedium?.copyWith(
              color: AppColors.of(context).mutedInk,
            ),
          ),
        const SizedBox(height: 12),
        child,
      ],
    );
  }
}

class _Sources extends ConsumerWidget {
  const _Sources();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final style = Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: AppColors.of(context).mutedInk);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Text(
          'Each figure is the average for a half hour, in UK time. Small wind '
          'farms on local networks are not included, and neither is Northern '
          'Ireland. Cable routes are drawn as simple curves.',
          style: style,
        ),
        Text(
          "Wind and pressure come from ECMWF's IFS weather model, not from "
          'measurements. It gives one value an hour, which stands for the half '
          'hour before it and the one after. Arrows and pressure lines are drawn '
          'between its values. The average wind counts each farm by its '
          'capacity.',
          style: style,
        ),
        Wrap(
          spacing: 16,
          children: [
            const OpenMeteoLink(),
            SourceLink(
              label: 'CC BY 4.0',
              uri: Uri.https('creativecommons.org', '/licenses/by/4.0/'),
            ),
          ],
        ),
        Text(
          '${elexonCredit(ref.watch(clockProvider)())} Contains public sector '
          'information licensed under the Open Government Licence v3.0. '
          'Turbine positions © OpenStreetMap contributors. Coastline: Natural '
          'Earth.',
          style: style,
        ),
        Wrap(
          spacing: 16,
          children: [
            const ElexonLicenceLink(),
            SourceLink(
              label: 'Open Government Licence',
              uri: Uri.https(
                'www.nationalarchives.gov.uk',
                '/doc/open-government-licence/version/3/',
              ),
            ),
          ],
        ),
      ],
    );
  }
}
