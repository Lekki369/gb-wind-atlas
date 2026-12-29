import 'dart:math' as math;

import 'package:flutter_map/flutter_map.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/presentation/theme/app_theme.dart';
import '../providers/weather_providers.dart';

/// Lines of equal air pressure, labelled in hPa.
class PressureLayer extends ConsumerWidget {
  const PressureLayer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final camera = MapCamera.of(context);
    return CustomPaint(
      size: camera.size,
      painter: PressurePainter(
        color: colors.mutedInk,
        background: colors.sea,
        lines: [
          for (final (:pressure, :points) in ref.watch(isobarsProvider))
            (
              pressure: pressure,
              points: points.map(camera.getOffsetFromOrigin).toList(),
            ),
        ],
      ),
    );
  }
}

typedef PressureLine = ({int pressure, List<Offset> points});

class PressurePainter extends CustomPainter {
  const PressurePainter({
    required this.lines,
    required this.color,
    required this.background,
  });

  /// A label goes on every 24th point, about 500 km along the line.
  static const _labelEvery = 24;
  static const _labelSpacing = 64;

  final List<PressureLine> lines;
  final Color color;
  final Color background;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..color = color.withValues(alpha: 0.5);
    for (final line in lines) {
      canvas.drawPath(Path()..addPolygon(line.points, false), stroke);
    }

    final labelled = <Offset>[];
    for (final (:pressure, :points) in lines) {
      for (
        var i = math.min(_labelEvery, points.length) ~/ 2;
        i > 0 && i < points.length - 1;
        i += _labelEvery
      ) {
        final at = points[i];
        if (labelled.any((other) => (other - at).distance < _labelSpacing)) {
          continue;
        }
        labelled.add(at);
        _label(canvas, '$pressure', at, (points[i + 1] - points[i - 1]));
      }
    }
  }

  /// Writes along the line, the right way up.
  void _label(Canvas canvas, String text, Offset at, Offset along) {
    final angle = math.atan(along.dy / along.dx);
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(angle.isNaN ? 0 : angle);
    final halo = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeJoin = StrokeJoin.round
      ..color = background;
    for (final paint in [halo, Paint()..color = color]) {
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(fontSize: 10, foreground: paint),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      painter
        ..paint(canvas, -painter.size.center(Offset.zero))
        ..dispose();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(PressurePainter old) =>
      old.lines != lines || old.color != color || old.background != background;
}
