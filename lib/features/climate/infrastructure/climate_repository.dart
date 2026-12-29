import '../../../core/infrastructure/bundled_files.dart';
import '../../../core/infrastructure/published_files.dart';
import '../domain/models/climate_report.dart';
import '../domain/models/el_nino_impacts.dart';
import '../domain/models/uk_wind_study.dart';

final class ClimateRepository {
  const ClimateRepository({required this.bundled, required this.published});

  final BundledFiles bundled;
  final PublishedFiles published;

  /// The published report, or the bundled one when it cannot be read.
  Future<ClimateReport> report() async {
    if (await published.read('climate') case final report?) {
      try {
        return _report(report);
      } on FormatException {
        // The bundled report shows its own dates, so an old one is visible.
      }
    }
    return _report(await bundled.read('climate'));
  }

  Future<ElNinoImpacts> impacts() async {
    if (await bundled.read('el_nino_impacts') case {
      'reviewed': final String reviewed,
      'bulletin': final Map<String, Object?> bulletin,
      'impacts': final List<Object?> impacts,
    }) {
      if (bulletin case {
        'summary': final String summary,
        'next': final String next,
      }) {
        return ElNinoImpacts(
          reviewed: DateTime.parse(reviewed),
          outlook: summary,
          outlookCitation: _citation(bulletin),
          nextOutlook: DateTime.parse(next),
          impacts: impacts.map(_impact).toList(growable: false),
        );
      }
    }
    throw const FormatException('Invalid impacts file.');
  }

  Future<UkWindStudy> ukWind() async {
    if (await bundled.read('uk_wind') case {
      'period': final String period,
      'rows': final List<Object?> rows,
    }) {
      return UkWindStudy(
        period: period,
        comparisons: rows.map(_comparison).toList(growable: false),
      );
    }
    throw const FormatException('Invalid British wind file.');
  }

  ClimateReport _report(Object? body) {
    if (body
        case {
          'weekly': final List<Object?> weekly,
          'seasons': {
            'relative': final Map<String, Object?> relative,
            'traditional': final Map<String, Object?> traditional,
          },
          'nao': {'daily': final List<Object?> naoDaily},
        }
        when weekly.isNotEmpty && relative.isNotEmpty && naoDaily.isNotEmpty) {
      return ClimateReport(
        weekly: weekly.map(_datedValue).toList(growable: false),
        events: {
          OceanIndex.relative: _events(relative),
          OceanIndex.traditional: _events(traditional),
        },
        naoDaily: naoDaily.map(_datedValue).toList(growable: false),
      );
    }
    throw const FormatException('Invalid climate report.');
  }

  Map<int, List<double>> _events(Map<String, Object?> events) => {
    for (final MapEntry(key: year, value: values) in events.entries)
      if (values is List<Object?>)
        int.parse(year): [
          for (final value in values)
            if (value is num) value.toDouble(),
        ],
  };

  DatedValue _datedValue(Object? row) {
    if (row case [final String date, final num value]) {
      return (date: DateTime.parse(date), value: value.toDouble());
    }
    throw const FormatException('Invalid dated value.');
  }

  Impact _impact(Object? row) {
    if (row case {
      'place': final String place,
      'latitude': final num latitude,
      'longitude': final num longitude,
      'kind': final String kind,
      'effect': final String effect,
      'summary': final String summary,
    }) {
      return Impact(
        place: place,
        latitude: latitude.toDouble(),
        longitude: longitude.toDouble(),
        kind: ImpactKind.values.byName(kind),
        effect: ImpactEffect.values.byName(effect),
        summary: summary,
        citation: _citation(row as Map<String, Object?>),
      );
    }
    throw const FormatException('Invalid impact.');
  }

  Citation _citation(Map<String, Object?> row) {
    if (row case {
      'source': final String source,
      'url': final String url,
      'published': final String published,
    }) {
      return (
        source: source,
        uri: Uri.parse(url),
        published: DateTime.parse(published),
      );
    }
    throw const FormatException('Invalid citation.');
  }

  WindComparison _comparison(Object? row) {
    if (row case {
      'label': final String label,
      'unit': final String unit,
      'mean': final num mean,
      'cases': final List<Object?> cases,
    }) {
      return (
        label: label,
        unit: unit,
        mean: mean.toDouble(),
        cases: [
          for (final item in cases)
            if (item case [final String name, final num percent])
              (label: name, percent: percent.toDouble()),
        ],
      );
    }
    throw const FormatException('Invalid wind comparison.');
  }
}
