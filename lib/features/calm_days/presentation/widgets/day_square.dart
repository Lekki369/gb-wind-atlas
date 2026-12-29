import 'package:material_ui/material_ui.dart';

import '../../../../core/presentation/theme/app_theme.dart';
import '../../domain/models/wind_day.dart';

/// Draws one day in the colour of its wind. A dot marks a calm day on which solar
/// made little too. A day without a number is only outlined.
void paintDay(
  Canvas canvas,
  Rect area, {
  required WindLevel? level,
  required bool dark,
  required AppColors colors,
}) {
  final square = RRect.fromRectAndRadius(area, const Radius.circular(3));
  if (level == null) {
    canvas.drawRRect(
      square.deflate(0.5),
      Paint()
        ..style = PaintingStyle.stroke
        ..color = colors.line,
    );
    return;
  }
  canvas.drawRRect(
    square,
    Paint()
      ..color = switch (level) {
        WindLevel.calm => colors.orange,
        WindLevel.low => colors.quietArea,
        WindLevel.medium => colors.paleBlue,
        WindLevel.high => colors.blue,
      },
  );
  if (dark && level == WindLevel.calm) {
    // The same in both themes, because orange is too.
    canvas.drawCircle(
      area.center,
      area.shortestSide * 0.17,
      Paint()..color = AppColors.light.ink,
    );
  }
}

/// What each colour means.
class CalendarKey extends StatelessWidget {
  const CalendarKey({required this.fleet, super.key});

  final Fleet fleet;

  @override
  Widget build(BuildContext context) {
    const levels = {
      WindLevel.calm: 'Calm: under 12%',
      WindLevel.low: '12 to 30%',
      WindLevel.medium: '30 to 50%',
      WindLevel.high: '50% or more',
    };
    return Wrap(
      spacing: 20,
      runSpacing: 6,
      children: [
        // How much solar panels made says nothing about today's wind farms.
        if (fleet == Fleet.then)
          const _Key(
            label: 'Calm and dark: solar under 8% too',
            level: WindLevel.calm,
            dark: true,
          ),
        for (final MapEntry(key: level, value: label) in levels.entries)
          _Key(label: label, level: level),
      ],
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({required this.label, required this.level, this.dark = false});

  final String label;
  final WindLevel level;
  final bool dark;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 8,
    children: [
      CustomPaint(
        size: const Size.square(16),
        painter: _KeyPainter(level, dark, AppColors.of(context)),
      ),
      Flexible(child: Text(label)),
    ],
  );
}

class _KeyPainter extends CustomPainter {
  const _KeyPainter(this.level, this.dark, this.colors);

  final WindLevel level;
  final bool dark;
  final AppColors colors;

  @override
  void paint(Canvas canvas, Size size) => paintDay(
    canvas,
    Offset.zero & size,
    level: level,
    dark: dark,
    colors: colors,
  );

  @override
  bool shouldRepaint(_KeyPainter old) =>
      old.level != level || old.dark != dark || old.colors != colors;
}
