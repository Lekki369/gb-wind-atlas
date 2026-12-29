import 'dart:math' as math;

import 'package:flutter_map/flutter_map.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/presentation/theme/app_theme.dart';
import '../providers/grid_map_providers.dart';
import 'draw_lines.dart';

/// Every mapped wind turbine, once the map is close enough to tell them apart.
class TurbineLayer extends ConsumerWidget {
  const TurbineLayer({required this.motion, super.key});

  static const minZoom = 8.5;

  final Animation<double> motion;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final camera = MapCamera.of(context);
    if (camera.zoom < minZoom) return const SizedBox.shrink();
    final turbines = ref.watch(turbinesProvider).value ?? const [];
    final bounds = camera.visibleBounds;
    return CustomPaint(
      size: camera.size,
      painter: _TurbinePainter(
        motion: motion,
        color: AppColors.of(context).blue,
        height: 6 + (camera.zoom - minZoom) * 4,
        bases: [
          for (final turbine in turbines)
            if (bounds.contains(turbine)) camera.getOffsetFromOrigin(turbine),
        ],
      ),
    );
  }
}

class _TurbinePainter extends CustomPainter {
  _TurbinePainter({
    required this.motion,
    required this.color,
    required this.height,
    required this.bases,
  }) : super(repaint: motion);

  final Animation<double> motion;
  final Color color;
  final double height;
  final List<Offset> bases;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final lines = <Offset>[];
    for (final (index, base) in bases.indexed) {
      final hub = base - Offset(0, height);
      lines.addAll([base, hub]);
      // A third of a turn looks the same as where it started, so it can loop.
      final turn = (motion.value + index * 0.37) * 2 * math.pi / 3;
      for (var blade = 0; blade < 3; blade++) {
        final angle = turn + blade * 2 * math.pi / 3;
        lines.addAll([
          hub,
          hub + Offset(math.cos(angle), math.sin(angle)) * height * 0.62,
        ]);
      }
    }
    drawLines(
      canvas,
      lines,
      Paint()
        ..color = color
        ..strokeWidth = math.max(1, height / 11),
    );
  }

  @override
  bool shouldRepaint(_TurbinePainter old) => true;
}
