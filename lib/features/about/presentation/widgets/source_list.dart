import 'package:material_ui/material_ui.dart';

import '../../../../core/presentation/theme/app_theme.dart';
import '../../../../core/presentation/widgets/source_link.dart';
import '../../source_code.dart';

typedef _Source = ({String shows, String from, Uri? uri, String updated});

/// Every kind of number on the site, with a link to where it can be checked.
class SourceList extends StatelessWidget {
  const SourceList({super.key});

  static Uri _elexon(String page) => Uri.https('bmrs.elexon.co.uk', page);

  static final _groups = <String, List<_Source>>{
    'Power and prices': [
      (
        shows: 'Wind power and other generation',
        from: 'Elexon, generation by fuel type',
        uri: _elexon('/generation-by-fuel-type'),
        updated: 'Every half hour',
      ),
      (
        shows: 'Flows through the cables',
        from: 'Elexon, interconnector flows',
        uri: _elexon('/interconnector-flows'),
        updated: 'Every half hour',
      ),
      (
        shows: 'Grid demand',
        from: 'Elexon, demand outturn',
        uri: _elexon('/demand-outturn'),
        updated: 'Every half hour',
      ),
      (
        shows: 'Wholesale price',
        from: 'Elexon, market index prices',
        uri: _elexon('/market-index-prices'),
        updated: 'Every half hour',
      ),
      (
        shows: 'Planned output of each wind farm',
        from: 'Elexon, data for each generating unit',
        uri: _elexon('/balancing-mechanism-bmu-view'),
        updated: 'Every half hour',
      ),
    ],
    'Weather and forecasts': [
      (
        shows: 'Wind and air pressure',
        from: 'ECMWF weather model, through Open-Meteo',
        uri: Uri.https('open-meteo.com', '/en/docs/ecmwf-api'),
        updated: 'Every three hours',
      ),
      (
        shows: 'Official wind forecast',
        from: 'National Energy System Operator, through Elexon',
        uri: _elexon('/wind-generation'),
        updated: 'Eight times a day',
      ),
      (
        shows: 'Power that the grid turned down',
        from: 'Elexon, data for each generating unit',
        uri: _elexon('/balancing-mechanism-bmu-view'),
        updated: 'Every half hour',
      ),
      (
        shows: 'Our wind forecast',
        from: 'This site’s own model, made from Elexon and ECMWF data',
        uri: sourceCode == null
            ? null
            : Uri.parse('$sourceCode/blob/main/research/wind_forecast.py'),
        updated: 'Every three hours. The model learns again every week',
      ),
    ],
    'Calm days': [
      (
        shows: 'Wind, solar and everything supplied, since 2009',
        from: 'National Energy System Operator, historic generation mix',
        uri: Uri.https(
          'www.neso.energy',
          '/data-portal/historic-generation-mix',
        ),
        updated: 'Every day',
      ),
      (
        shows: 'Past wind and air pressure',
        from: 'ERA5 weather record, through Open-Meteo',
        uri: Uri.https('open-meteo.com', '/en/docs/historical-weather-api'),
        updated: 'Every day, about six days late',
      ),
      (
        shows: 'Past days with today’s wind farms',
        from: 'This site’s own model, made from NESO, Elexon and ERA5 data',
        uri: sourceCode == null
            ? null
            : Uri.parse('$sourceCode/blob/main/research/calm_days.py'),
        updated: 'Every day',
      ),
    ],
    'Wind farms and map': [
      (
        shows: 'Capacity, turbines and opening year',
        from: 'UK government, Renewable Energy Planning Database',
        uri: Uri.https(
          'www.gov.uk',
          '/government/publications/'
              'renewable-energy-planning-database-quarterly-extract',
        ),
        updated: 'By hand, from a quarterly list',
      ),
      (
        shows: 'Turbine positions',
        from: 'OpenStreetMap',
        uri: Uri.https('www.openstreetmap.org', '/copyright'),
        updated: 'By hand',
      ),
      (
        shows: 'Coastlines',
        from: 'Natural Earth',
        uri: Uri.https('www.naturalearthdata.com', '/'),
        updated: 'By hand',
      ),
    ],
    'El Niño': [
      (
        shows: 'Pacific temperature and the NAO',
        from: 'NOAA Climate Prediction Center',
        uri: Uri.https('www.cpc.ncep.noaa.gov', '/data/indices/'),
        updated: 'Every day',
      ),
      (
        shows: 'What El Niño is causing',
        from: 'World Meteorological Organization and UN News',
        uri: Uri.https('wmo.int', '/publication-series/el-ninola-nina-updates'),
        updated: 'By hand. The El Niño page has a link and date for each',
      ),
      (
        shows: 'British wind in past winters',
        from: 'NASA POWER, 1981 to 2025',
        uri: Uri.https('power.larc.nasa.gov', '/'),
        updated: 'By hand',
      ),
    ],
  };

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final muted = TextStyle(color: AppColors.of(context).mutedInk);
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 640;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (index, MapEntry(key: name, value: sources))
                in _groups.entries.indexed) ...[
              if (index > 0) const SizedBox(height: 28),
              Semantics(
                header: true,
                child: Text(
                  name,
                  style: text.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              for (final source in sources) ...[
                const Divider(height: 1),
                _Row(source: source, wide: wide, muted: muted),
              ],
            ],
          ],
        );
      },
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.source, required this.wide, required this.muted});

  final _Source source;
  final bool wide;
  final TextStyle muted;

  @override
  Widget build(BuildContext context) {
    final shows = Text(source.shows);
    final from = switch (source.uri) {
      null => Text(source.from),
      final uri => SourceLink(label: source.from, uri: uri),
    };
    final updated = Text(
      wide ? source.updated : 'Updated: ${source.updated}',
      style: muted,
    );
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: wide
            ? Row(
                spacing: 24,
                children: [
                  Expanded(flex: 4, child: shows),
                  Expanded(
                    flex: 5,
                    child: Align(alignment: Alignment.centerLeft, child: from),
                  ),
                  Expanded(flex: 4, child: updated),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [shows, from, updated],
              ),
      ),
    );
  }
}
