/// British wind in one kind of month or winter, compared with normal.
typedef WindComparison = ({
  String label,
  String unit,
  double mean,
  List<({String label, double percent})> cases,
});

/// The result of `research/el_nino_uk_wind.py`.
class UkWindStudy {
  const UkWindStudy({required this.period, required this.comparisons});

  final String period;
  final List<WindComparison> comparisons;
}
