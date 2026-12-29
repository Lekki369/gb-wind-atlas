import 'package:flutter_map/flutter_map.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/presentation/theme/app_theme.dart';
import '../../infrastructure/grid_map_repository.dart';

/// Coastlines, with Great Britain standing out.
class LandLayer extends StatelessWidget {
  const LandLayer({required this.land, super.key});

  final Land land;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return PolygonLayer(
      polygons: [
        for (final outline in land.elsewhere)
          Polygon(
            points: outline,
            color: colors.land,
            borderColor: colors.sea,
            borderStrokeWidth: 1,
          ),
        for (final outline in land.greatBritain) ...[
          Polygon(
            points: outline,
            borderColor: colors.coast.withValues(alpha: 0.18),
            borderStrokeWidth: 7,
          ),
          Polygon(
            points: outline,
            color: colors.greatBritain,
            borderColor: colors.coast,
            borderStrokeWidth: 1,
          ),
        ],
      ],
    );
  }
}
