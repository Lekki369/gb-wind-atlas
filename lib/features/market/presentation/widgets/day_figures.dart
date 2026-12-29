import 'package:material_ui/material_ui.dart';

import '../../../../core/presentation/utils/format_number.dart';
import '../../../../core/presentation/utils/format_time.dart';
import '../../../../core/presentation/widgets/labeled_figure.dart';
import '../../domain/models/market_day.dart';

/// What power cost over one day, and what it was worth while the wind blew.
class DayFigures extends StatelessWidget {
  const DayFigures({required this.day, super.key});

  final MarketDay day;

  @override
  Widget build(BuildContext context) {
    final average = day.averagePrice;
    final wind = day.windPrice;
    final below = day.belowZero;
    final gap = day.missing == 0
        ? null
        : day.missing == 1
        ? '1 half hour is missing'
        : '${day.missing} half hours are missing';
    final averages = [
      LabeledFigure(
        label: 'Average price',
        value: _price(average),
        note: gap ?? 'All half hours count equally',
      ),
      LabeledFigure(
        label: 'Average price for wind',
        value: _price(wind),
        note: average == null || wind == null
            ? gap
            : _comparison(wind - average),
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = constraints.maxWidth < 520;
        return Wrap(
          spacing: narrow ? 16 : 48,
          runSpacing: 16,
          children: [
            // Side by side on phones too, because they are for comparing.
            for (final figure in averages)
              SizedBox(
                width: narrow ? (constraints.maxWidth - 16) / 2 : null,
                child: figure,
              ),
            LabeledFigure(
              label: 'Price below zero',
              value: below.isEmpty ? 'Never' : formatHours(day.timeBelowZero),
              note: below.isEmpty
                  ? null
                  : [
                      for (final run in below)
                        '${formatUkClock(run.start)} to '
                            '${formatUkClock(run.end)}',
                    ].join(', '),
            ),
          ],
        );
      },
    );
  }

  static String _price(double? price) =>
      price == null ? 'No average' : formatPounds(price);

  static String _comparison(double difference) {
    final size = formatPounds(difference.abs());
    if (size == formatPounds(0)) return 'Same as the average price';
    return '$size ${difference < 0 ? 'below' : 'above'} the average price';
  }
}
