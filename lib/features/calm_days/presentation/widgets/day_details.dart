import 'package:material_ui/material_ui.dart';

import '../../../../core/presentation/theme/app_theme.dart';
import '../../../../core/presentation/utils/format_number.dart';
import '../../../../core/presentation/utils/format_time.dart';
import '../../../../core/presentation/widgets/labeled_figure.dart';
import '../../domain/models/calm_record.dart';
import '../../domain/models/wind_day.dart';
import 'day_weather_map.dart';

/// One day's figures and the weather behind them.
class DayDetails extends StatelessWidget {
  const DayDetails({
    required this.day,
    required this.year,
    required this.onStep,
    super.key,
  });

  final WindDay day;
  final CalmYear year;

  /// Moves one day back or on. Null where the record ends.
  final VoidCallback? Function(int days) onStep;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final muted = TextStyle(color: AppColors.of(context).mutedInk);
    final figures = _Figures(day: day);
    final weather = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: switch (day.weather) {
        null => [
          Text('The type of weather for this day is not in yet.', style: muted),
        ],
        final weather => [
          Text(weather.name, style: text.titleMedium),
          Text(weather.meaning, style: muted),
        ],
      },
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  '${formatWeekday(day.date)} ${formatDate(day.date)}',
                  style: text.titleLarge,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Previous day',
              onPressed: onStep(-1),
              icon: const Icon(Icons.chevron_left),
            ),
            IconButton(
              tooltip: 'Next day',
              onPressed: onStep(1),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        Text(_sentence, style: text.titleMedium),
        const SizedBox(height: 20),
        LayoutBuilder(
          builder: (context, constraints) {
            final map = DayWeatherMap(date: day.date);
            return constraints.maxWidth >= 720
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 40,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 28,
                          children: [figures, weather],
                        ),
                      ),
                      Expanded(child: map),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 20,
                    children: [figures, weather, map],
                  );
          },
        ),
      ],
    );
  }

  String get _sentence {
    final share = day.share(year.fleet);
    if (share == null) return 'The numbers for this day are not in yet.';
    final part = formatPercent(share);
    final calmest = day.date == year.calmest?.date
        ? ' It ${year.fleet == Fleet.then ? 'is' : 'would be'} the calmest day '
              'of ${year.year}${year.isOver ? '' : ' so far'}.'
        : '';
    return switch (year.fleet) {
      Fleet.then =>
        '${!day.isCalm(Fleet.then)
                ? ''
                : day.isDark
                ? 'Calm and dark. '
                : 'Calm. '}'
            'Wind made $part of Britain’s electricity.$calmest',
      Fleet.today =>
        '${day.isCalm(Fleet.today) ? 'Calm. ' : ''}Today’s wind farms would '
            'have made $part of the electricity that Britain uses now.$calmest',
    };
  }
}

class _Figures extends StatelessWidget {
  const _Figures({required this.day});

  static const _unknown = 'Not known yet';

  final WindDay day;

  @override
  Widget build(BuildContext context) {
    String power(int? megawatts) =>
        megawatts == null ? _unknown : '${formatGigawatts(megawatts)} GW';
    String? part(double? share, String of) =>
        share == null ? null : '${formatPercent(share)} of $of';
    final figures = [
      LabeledFigure(
        label: 'Wind power',
        value: power(day.wind),
        note: part(day.share(Fleet.then), 'supply'),
      ),
      LabeledFigure(
        label: 'Solar power',
        value: power(day.solar),
        note: part(day.solarShare, 'supply'),
      ),
      LabeledFigure(
        label: 'Wind speed',
        value: switch (day.windSpeed) {
          null => _unknown,
          final speed => '${speed.toStringAsFixed(1)} m/s',
        },
        note: switch (day.windSpeed) {
          null => null,
          final speed => '${formatMilesPerHour(speed)} at the wind farms',
        },
      ),
      LabeledFigure(
        label: 'With today’s wind farms',
        value: power(day.windToday),
        note: part(day.share(Fleet.today), 'what is used now'),
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 24.0;
        final width = (constraints.maxWidth - gap) / 2;
        return Wrap(
          spacing: gap,
          runSpacing: 20,
          children: [
            for (final figure in figures) SizedBox(width: width, child: figure),
          ],
        );
      },
    );
  }
}
