import 'package:material_ui/material_ui.dart';

import '../../../../core/domain/uk_time.dart';
import '../../../../core/presentation/theme/app_theme.dart';
import '../../../../core/presentation/utils/format_time.dart';
import '../../../../core/presentation/widgets/chart_key.dart';
import '../../domain/models/wind_forecast.dart';
import '../../domain/models/wind_model.dart';

/// How close each forecast was, over the past week and over a longer test.
class ForecastScores extends StatelessWidget {
  const ForecastScores({required this.forecast, required this.test, super.key});

  final WindForecast forecast;
  final ModelTest test;

  @override
  Widget build(BuildContext context) {
    final score = forecast.score;
    final week = _Period(
      name: 'The past week',
      official: score?.official,
      ours: score?.ours,
      note: score == null
          ? 'There is no score until both forecasts, output and turned-down '
                'power have all loaded.'
          : 'From ${formatDay(toUkTime(forecast.start))}, over ${score.hours} '
                'hours. A week is too short to show which is better.',
    );
    final months = _Period(
      name:
          '${test.from.year == test.to.year ? formatDay(test.from) : formatDate(test.from)}'
          ' to ${formatDate(test.to)}',
      official: test.official,
      ours: test.ours,
      note:
          '${test.gap.low < 0 && test.gap.high > 0 ? 'The gap is small enough to be chance. ' : ''}'
          'Guessing the same as the day before would be off by '
          '${_gigawatts(test.yesterday.error)} GW. Our model had not seen '
          'these days when it forecast them. But we changed how it handles new '
          'wind farms after a first try on the same days, so this test '
          'flatters it a little.',
    );
    return LayoutBuilder(
      builder: (context, constraints) => constraints.maxWidth >= 640
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 48,
              children: [
                Expanded(child: week),
                Expanded(child: months),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 32,
              children: [week, months],
            ),
    );
  }
}

String _gigawatts(double megawatts) => (megawatts / 1000).toStringAsFixed(2);

class _Period extends StatelessWidget {
  const _Period({
    required this.name,
    required this.official,
    required this.ours,
    required this.note,
  });

  final String name;
  final Score? official;
  final Score? ours;
  final String note;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final muted = TextStyle(color: colors.mutedInk);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(name, style: muted),
        if ((official, ours) case (final official?, final ours?)) ...[
          Text(_verdict(official, ours), style: text.titleMedium),
          const SizedBox(height: 12),
          Table(
            columnWidths: const {
              0: FixedColumnWidth(96),
              1: FlexColumnWidth(5),
              2: FlexColumnWidth(6),
            },
            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
            border: TableBorder(
              horizontalInside: BorderSide(color: colors.line),
            ),
            children: [
              TableRow(
                children: [
                  const SizedBox.shrink(),
                  _Cell('Average error', style: muted),
                  _Cell('Bias', style: muted),
                ],
              ),
              for (final (name, color, score) in [
                ('Official', colors.ink, official),
                ('Ours', colors.magenta, ours),
              ])
                TableRow(
                  children: [
                    ChartKey.line(label: name, color: color),
                    _Cell(
                      '${_gigawatts(score.error)} GW',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    _Cell(_describeBias(score.bias)),
                  ],
                ),
            ],
          ),
        ],
        const SizedBox(height: 8),
        Text(note, style: muted),
      ],
    );
  }

  static String _verdict(Score official, Score ours) {
    if (_gigawatts(official.error) == _gigawatts(ours.error)) {
      return 'Both forecasts were equally close';
    }
    return official.error < ours.error
        ? 'The official forecast was closer'
        : 'Our forecast was closer';
  }

  static String _describeBias(double bias) {
    final size = _gigawatts(bias.abs());
    if (size == _gigawatts(0)) return 'None';
    return '$size GW too ${bias < 0 ? 'low' : 'high'}';
  }
}

class _Cell extends StatelessWidget {
  const _Cell(this.text, {this.style});

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
    child: Text(text, textAlign: TextAlign.right, style: style),
  );
}
