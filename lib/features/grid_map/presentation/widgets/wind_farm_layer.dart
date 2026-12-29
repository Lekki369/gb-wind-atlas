import 'dart:math' as math;

import 'package:flutter_map/flutter_map.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/presentation/theme/app_theme.dart';
import '../../../../core/presentation/utils/format_number.dart';
import '../../domain/models/wind.dart';
import '../../domain/models/wind_farm.dart';
import '../providers/grid_map_providers.dart';
import '../providers/weather_providers.dart';
import 'draw_lines.dart';
import 'wind_layer.dart';

/// The wind farms, as circles from afar and as names once turbines show.
class WindFarmLayer extends ConsumerWidget {
  const WindFarmLayer({
    required this.motion,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  static const _nameZoom = 8.8;

  final Animation<double> motion;
  final WindFarm? selected;
  final ValueChanged<WindFarm> onSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final farms = ref.watch(windFarmsProvider).value ?? const [];
    final outputs = ref.watch(farmOutputsProvider).megawatts;
    final winds =
        ref.watch(selectedWeatherProvider).hour?.farmWinds ?? const {};
    final zoom = MapCamera.of(context).zoom;
    final scale = (1 + (zoom - 5.8) * 0.5).clamp(0.65, 1.6);
    return MarkerLayer(
      markers: [
        for (final farm in farms)
          if (zoom >= _nameZoom)
            Marker(
              key: ValueKey(farm.id),
              point: farm.position,
              width: 190,
              height: 28,
              child: _Tappable(
                farm: farm,
                output: outputs[farm.id],
                wind: winds[farm.id],
                onTap: () => onSelected(farm),
                child: _NameTag(farm: farm, selected: farm.id == selected?.id),
              ),
            )
          else
            Marker(
              key: ValueKey(farm.id),
              point: farm.position,
              width: math.max(24, _radius(farm) * scale * 2),
              height: math.max(24, _radius(farm) * scale * 2),
              child: _Tappable(
                farm: farm,
                output: outputs[farm.id],
                wind: winds[farm.id],
                onTap: () => onSelected(farm),
                child: CustomPaint(
                  painter: WindFarmPainter(
                    motion: motion,
                    radius: _radius(farm) * scale,
                    share: switch (outputs[farm.id]) {
                      null => null,
                      final output => output / farm.capacity,
                    },
                    colors: AppColors.of(context),
                  ),
                ),
              ),
            ),
      ],
    );
  }

  /// Makes the circle's area match the capacity.
  static double _radius(WindFarm farm) => math.sqrt(farm.capacity) * 0.46;
}

class _Tappable extends StatelessWidget {
  const _Tappable({
    required this.farm,
    required this.output,
    required this.wind,
    required this.onTap,
    required this.child,
  });

  final WindFarm farm;
  final double? output;
  final Wind? wind;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final output = this.output;
    return Tooltip(
      message: [
        farm.name,
        output == null
            ? 'No plan reported'
            : 'Planned: ${formatMegawatts(output)} of '
                  '${formatMegawatts(farm.capacity)} MW',
        if (wind case final wind?) 'Wind: ${describeWind(wind)}',
      ].join('\n'),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: child,
        ),
      ),
    );
  }
}

class _NameTag extends StatelessWidget {
  const _NameTag({required this.farm, required this.selected});

  final WindFarm farm;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Center(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: selected ? colors.blue : colors.line),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Text(
            '${farm.name} · ${farm.turbines} turbines',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textScaler: TextScaler.noScaling,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
          ),
        ),
      ),
    );
  }
}

/// A ring for capacity, filled by [share] of it, with turning blades.
class WindFarmPainter extends CustomPainter {
  WindFarmPainter({
    required this.motion,
    required this.radius,
    required this.share,
    required this.colors,
  }) : super(repaint: motion);

  final Animation<double> motion;
  final double radius;

  /// Null when the farm reported no plan.
  final double? share;
  final AppColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final share = this.share;
    final color = share == null ? colors.quietMark : colors.blue;
    canvas
      ..drawCircle(
        center,
        radius,
        Paint()..color = colors.surface.withValues(alpha: 0.55),
      )
      ..drawCircle(
        center,
        radius * math.sqrt((share ?? 0).clamp(0, 1)),
        Paint()..color = color.withValues(alpha: 0.7),
      )
      ..drawCircle(
        center,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = color,
      );
    final turn = share == null || share == 0
        ? 0.0
        : motion.value * 2 * math.pi / 3;
    drawLines(
      canvas,
      [
        for (var blade = 0; blade < 3; blade++) ...[
          center,
          center +
              Offset.fromDirection(
                turn - math.pi / 2 + blade * 2 * math.pi / 3,
                radius * 0.78,
              ),
        ],
      ],
      Paint()
        ..color = colors.ink
        ..strokeWidth = math.max(1, radius * 0.13),
    );
  }

  @override
  bool shouldRepaint(WindFarmPainter old) =>
      old.radius != radius || old.share != share || old.colors != colors;
}
