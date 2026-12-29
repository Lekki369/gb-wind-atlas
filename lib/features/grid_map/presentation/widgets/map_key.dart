import 'package:material_ui/material_ui.dart';

import '../../../../core/presentation/theme/app_theme.dart';
import '../../domain/models/wind.dart';
import 'pressure_layer.dart';
import 'wind_farm_layer.dart';
import 'wind_layer.dart';

/// What the marks on the map mean.
class MapKey extends StatelessWidget {
  const MapKey({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    Widget row(Widget mark, String text) => Row(
      spacing: 12,
      children: [
        SizedBox.square(dimension: 28, child: Center(child: mark)),
        Expanded(child: Text(text)),
      ],
    );
    CustomPaint farm(double? share) => CustomPaint(
      size: const Size.square(28),
      painter: WindFarmPainter(
        motion: kAlwaysDismissedAnimation,
        radius: 12,
        share: share,
        colors: colors,
      ),
    );
    return Column(
      spacing: 8,
      children: [
        row(
          farm(0.6),
          'A wind farm. The ring is its capacity, and the filled part is what '
          'it plans to generate.',
        ),
        row(farm(null), 'A wind farm with no plan available.'),
        row(
          Icon(Icons.double_arrow, size: 20, color: colors.orange),
          'A power cable. Arrows show which way the power flows.',
        ),
        row(
          CustomPaint(
            size: const Size.square(28),
            painter: WindPainter(
              color: colors.blue,
              arrows: const [
                (
                  at: Offset(14, 14),
                  wind: Wind(speed: 13, from: 250),
                  phase: 0,
                ),
              ],
            ),
          ),
          'Wind 100 m up, about as high as the middle of a large turbine. A '
          'longer arrow means stronger wind.',
        ),
        row(
          CustomPaint(
            size: const Size.square(28),
            painter: PressurePainter(
              color: colors.mutedInk,
              background: colors.surface,
              lines: const [
                (
                  pressure: 1012,
                  points: [Offset(0, 17), Offset(14, 14), Offset(28, 11)],
                ),
              ],
            ),
          ),
          'A line of equal air pressure, in hPa. The closer the lines, the '
          'stronger the wind.',
        ),
      ],
    );
  }
}
