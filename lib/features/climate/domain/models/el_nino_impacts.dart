enum ImpactKind { reported, forecast }

enum ImpactEffect { wetter, drier }

typedef Citation = ({String source, Uri uri, DateTime published});

class Impact {
  const Impact({
    required this.place,
    required this.latitude,
    required this.longitude,
    required this.kind,
    required this.effect,
    required this.summary,
    required this.citation,
  });

  final String place;
  final double latitude;
  final double longitude;
  final ImpactKind kind;
  final ImpactEffect effect;
  final String summary;
  final Citation citation;
}

/// A hand-checked list. [reviewed] is the day someone last confirmed it.
class ElNinoImpacts {
  const ElNinoImpacts({
    required this.reviewed,
    required this.outlook,
    required this.outlookCitation,
    required this.nextOutlook,
    required this.impacts,
  });

  final DateTime reviewed;
  final String outlook;
  final Citation outlookCitation;
  final DateTime nextOutlook;
  final List<Impact> impacts;
}
