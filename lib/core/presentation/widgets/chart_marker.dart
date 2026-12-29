import 'package:fl_chart/fl_chart.dart';

import '../theme/app_theme.dart';

/// A thin vertical line, with a dot on each series, where a chart is touched.
GetTouchedSpotIndicator chartMarker(AppColors colors) =>
    (bar, indexes) => [
      for (final _ in indexes)
        TouchedSpotIndicatorData(
          FlLine(color: colors.quietMark, strokeWidth: 1),
          FlDotData(
            getDotPainter: (_, _, _, _) => FlDotCirclePainter(
              radius: 4,
              color: bar.color ?? colors.blue,
              strokeWidth: 2,
              strokeColor: colors.surface,
            ),
          ),
        ),
    ];
