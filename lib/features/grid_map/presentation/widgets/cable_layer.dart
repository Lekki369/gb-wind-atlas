import 'dart:math' as math;

import 'package:flutter_map/flutter_map.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:latlong2/latlong.dart' hide Path;
import 'package:material_ui/material_ui.dart';

import '../../../../core/presentation/theme/app_theme.dart';
import '../../../../core/presentation/utils/format_number.dart';
import '../../../overview/domain/models/interconnector.dart';
import '../../../replay/presentation/providers/replay_notifier.dart';
import 'draw_lines.dart';

/// Cables to other countries, with arrows moving the way the power flows.
class CableLayer extends ConsumerWidget {
  const CableLayer({required this.motion, super.key});

  final Animation<double> motion;

  /// The labels cover each other when the map is any smaller.
  static const _labelZoom = 4.57;

  /// Clear places for each label, beside its cables.
  static const _labels = {
    'Norway': LatLng(58.0, 3.1),
    'Denmark': LatLng(53.75, 4.6),
    'Netherlands': LatLng(52.5, 4.9),
    'Belgium': LatLng(51.2, 4.6),
    'France': LatLng(49.9, 2),
    'Ireland': LatLng(52.85, -6.4),
    'Northern Ireland': LatLng(54.75, -7.4),
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final snapshot = ref.watch(selectedSnapshotProvider);
    final camera = MapCamera.of(context);
    return Stack(
      children: [
        CustomPaint(
          size: camera.size,
          painter: _CablePainter(
            motion: motion,
            color: colors.orange,
            idleColor: colors.quietMark,
            arrowColor: colors.ink,
            cables: [
              for (final cable in Interconnector.values)
                (
                  far: camera.getOffsetFromOrigin(cable.farEnd),
                  british: camera.getOffsetFromOrigin(cable.britishEnd),
                  imports: snapshot?.importsThrough([cable]) ?? 0,
                ),
            ],
          ),
        ),
        if (snapshot != null && camera.zoom >= _labelZoom)
          MarkerLayer(
            markers: [
              for (final MapEntry(key: country, value: point)
                  in _labels.entries)
                Marker(
                  point: point,
                  width: 104,
                  height: 36,
                  child: _FlowLabel(
                    country: country,
                    imports: snapshot.importsThrough(
                      Interconnector.values.where((c) => c.country == country),
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

/// For example "1.4 GW in" or "40 MW out".
String describeFlow(int? imports) {
  if (imports == null) return 'Not reported';
  if (imports == 0) return 'No flow';
  final size = imports.abs();
  return '${size < 100 ? '$size MW' : '${formatGigawatts(size)} GW'} '
      '${imports < 0 ? 'out' : 'in'}';
}

class _FlowLabel extends StatelessWidget {
  const _FlowLabel({required this.country, required this.imports});

  final String country;
  final int? imports;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return IgnorePointer(
      child: Center(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surface.withValues(alpha: 0.88),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: colors.line),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            child: Text.rich(
              TextSpan(
                text: '$country\n',
                style: TextStyle(color: colors.mutedInk),
                children: [
                  TextSpan(
                    text: describeFlow(imports),
                    style: TextStyle(
                      color: colors.ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              textAlign: TextAlign.center,
              textScaler: TextScaler.noScaling,
              style: const TextStyle(fontSize: 11, height: 1.25),
            ),
          ),
        ),
      ),
    );
  }
}

class _CablePainter extends CustomPainter {
  _CablePainter({
    required this.motion,
    required this.cables,
    required this.color,
    required this.idleColor,
    required this.arrowColor,
  }) : super(repaint: motion);

  static const _arrowSpacing = 26.0;

  final Animation<double> motion;
  final List<({Offset far, Offset british, int imports})> cables;
  final Color color;
  final Color idleColor;
  final Color arrowColor;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final arrows = <Offset>[];
    for (final (:far, :british, :imports) in cables) {
      final across = british - far;
      final bend =
          Offset.lerp(far, british, 0.5)! +
          Offset(-across.dy, across.dx) * 0.12;
      final (from, to) = imports < 0 ? (british, far) : (far, british);
      final path = Path()
        ..moveTo(from.dx, from.dy)
        ..quadraticBezierTo(bend.dx, bend.dy, to.dx, to.dy);
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 1.5 + 2.5 * math.min(1, imports.abs() / 1400)
          ..color = imports == 0 ? idleColor : color,
      );
      if (imports == 0) continue;

      final line = path.computeMetrics().first;
      final start = line.length < _arrowSpacing
          ? line.length * motion.value
          : _arrowSpacing * motion.value;
      for (var at = start; at < line.length; at += _arrowSpacing) {
        final tangent = line.getTangentForOffset(at)!;
        final tip = tangent.position;
        for (final side in const [2.5, -2.5]) {
          final angle = -tangent.angle + side;
          arrows
            ..add(tip)
            ..add(tip + Offset(math.cos(angle), math.sin(angle)) * 5);
        }
      }
    }
    drawLines(
      canvas,
      arrows,
      Paint()
        ..strokeWidth = 1.6
        ..color = arrowColor,
    );
  }

  @override
  bool shouldRepaint(_CablePainter old) => true;
}
