import 'dart:math' as math;

import 'package:flutter_map/flutter_map.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/presentation/theme/app_theme.dart';
import '../../domain/models/weather_grid.dart';
import '../../domain/models/wind.dart';
import '../providers/weather_providers.dart';
import 'draw_lines.dart';

/// Arrows that move with the wind, longer where it is stronger.
class WindLayer extends ConsumerWidget {
  const WindLayer({required this.motion, super.key});

  /// Null while motion is off.
  final Animation<double>? motion;

  /// The least distance between arrows in a row. The most is twice this.
  static const _spacing = 56;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final grid = ref.watch(selectedWeatherProvider.select((s) => s.hour?.grid));
    if (grid == null) return const SizedBox.shrink();
    final camera = MapCamera.of(context);
    return CustomPaint(
      size: camera.size,
      painter: WindPainter(
        motion: motion,
        color: AppColors.of(context).blue,
        arrows: _arrows(grid, camera),
      ),
    );
  }

  /// Places that stay put on the map while it is dragged. Every other row is
  /// moved along by half a step, and zooming in halves the steps.
  static List<WindArrow> _arrows(WeatherGrid grid, MapCamera camera) {
    const corner = WeatherGrid.southWest;
    final bounds = camera.visibleBounds;
    final pixels =
        WeatherGrid.longitudeStep * 256 * math.pow(2, camera.zoom) / 360;
    final halvings = (math.log(pixels / _spacing) / math.ln2).floor();
    final step = math.pow(2, -halvings).toDouble();
    final rowStep = step / 2;
    int row(double latitude) =>
        ((latitude - corner.latitude) / WeatherGrid.latitudeStep / rowStep)
            .round();
    int column(double longitude) =>
        ((longitude - corner.longitude) / WeatherGrid.longitudeStep / step)
            .round();
    return [
      for (
        var r = math.max(0, row(bounds.south));
        r <= math.min((WeatherGrid.rows - 1) / rowStep, row(bounds.north));
        r++
      )
        for (
          var c = math.max(0, column(bounds.west) - 1);
          c <= math.min((WeatherGrid.columns - 1) / step, column(bounds.east));
          c++
        )
          if (WeatherGrid.positionOf(
                r * rowStep,
                (c + (r.isOdd ? 0.5 : 0)) * step,
              )
              case final place)
            if (grid.windAt(place) case final wind?)
              (
                at: camera.getOffsetFromOrigin(place),
                wind: wind,
                phase: (r * 0.37 + c * 0.61) % 1,
              ),
    ];
  }
}

/// For example "14.2 m/s from the south-west".
String describeWind(Wind wind) =>
    '${wind.speed.toStringAsFixed(1)} m/s from the ${wind.compassPoint}';

/// [phase] keeps neighbouring arrows from moving in step.
typedef WindArrow = ({Offset at, Wind wind, double phase});

class WindPainter extends CustomPainter {
  WindPainter({required this.arrows, required this.color, this.motion})
    : super(repaint: motion);

  final List<WindArrow> arrows;
  final Color color;
  final Animation<double>? motion;

  /// Arrows fade in this many steps, so that each step is drawn in one go.
  static const _fades = 10;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final motion = this.motion;
    final byFade = List.generate(_fades + 1, (_) => <Offset>[]);
    for (final (:at, :wind, :phase) in arrows) {
      // Each arrow drifts past its place, fading in and out at the ends.
      final time = motion == null ? 0.5 : (motion.value + phase) % 1;
      // On screen, angles start in the east and go clockwise.
      final angle = (wind.from + 90) * math.pi / 180;
      final middle =
          at + Offset.fromDirection(angle, (time - 0.5) * wind.speed * 1.8);
      final half = Offset.fromDirection(angle, 3 + wind.speed * 0.6);
      final tip = middle + half;
      final fade = math.min(1, 3 * math.sin(time * math.pi));
      byFade[(fade * _fades).round()].addAll([
        middle - half,
        tip,
        tip,
        tip + Offset.fromDirection(angle + 2.55, 5.5),
        tip,
        tip + Offset.fromDirection(angle - 2.55, 5.5),
      ]);
    }
    for (final (step, lines) in byFade.indexed) {
      drawLines(
        canvas,
        lines,
        Paint()
          ..strokeWidth = 1.5
          ..color = color.withValues(alpha: 0.75 * step / _fades),
      );
    }
  }

  @override
  bool shouldRepaint(WindPainter old) => true;
}
