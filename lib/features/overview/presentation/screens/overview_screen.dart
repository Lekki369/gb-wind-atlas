import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/presentation/theme/app_theme.dart';
import '../../../grid_map/presentation/providers/grid_map_providers.dart';
import '../../../grid_map/presentation/widgets/wind_farm_details.dart';
import '../../../grid_map/presentation/widgets/wind_map.dart';
import '../../../replay/presentation/widgets/timeline.dart';
import '../routes/overview_routes.dart';
import '../widgets/overview_panel.dart';
import '../widgets/panel_sheet.dart';

/// The live map, with figures beside it when wide and below it when narrow.
class OverviewScreen extends ConsumerWidget {
  const OverviewScreen({this.farmId, super.key});

  final String? farmId;

  static const _panelWidth = 340.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final farm = ref
        .watch(windFarmsProvider)
        .value
        ?.where((farm) => farm.id == farmId)
        .firstOrNull;
    void open(String? id) => context.goNamed(
      OverviewRoutes.overviewName,
      queryParameters: {OverviewRoutes.farm: ?id},
    );

    final panel = farm == null
        ? OverviewPanel(onFarm: (farm) => open(farm.id))
        : WindFarmDetails(farm: farm, onBack: () => open(null));

    return PopScope(
      canPop: farm == null,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) open(null);
      },
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 720;
                  final map = WindMap(
                    selected: farm,
                    onSelected: (farm) => open(farm.id),
                    covered: wide
                        ? const EdgeInsets.only(left: _panelWidth + 16)
                        : const EdgeInsets.only(bottom: PanelSheet.peek),
                  );
                  if (!wide) {
                    return Stack(
                      children: [
                        Positioned.fill(child: map),
                        PanelSheet(
                          height: constraints.maxHeight,
                          subject: farmId,
                          child: panel,
                        ),
                      ],
                    );
                  }
                  return Stack(
                    children: [
                      Positioned.fill(child: map),
                      Positioned(
                        left: 16,
                        top: 16,
                        bottom: 16,
                        width: _panelWidth,
                        child: Align(
                          alignment: Alignment.topCenter,
                          child: _SidePanel(
                            key: ValueKey(farmId),
                            child: panel,
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            const Timeline(),
          ],
        ),
      ),
    );
  }
}

class _SidePanel extends StatelessWidget {
  const _SidePanel({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Material(
      color: colors.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: colors.line),
        borderRadius: BorderRadius.circular(12),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: child,
      ),
    );
  }
}
