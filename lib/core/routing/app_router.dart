import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../features/about/presentation/routes/about_routes.dart';
import '../../features/calm_days/presentation/routes/calm_days_routes.dart';
import '../../features/climate/presentation/routes/climate_routes.dart';
import '../../features/forecast/presentation/routes/forecast_routes.dart';
import '../../features/market/presentation/routes/market_routes.dart';
import '../../features/overview/presentation/routes/overview_routes.dart';
import '../presentation/layout/app_shell.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => AppShell(shell: shell),
        branches: [
          StatefulShellBranch(routes: OverviewRoutes.routes),
          StatefulShellBranch(routes: ForecastRoutes.routes),
          StatefulShellBranch(routes: MarketRoutes.routes),
          StatefulShellBranch(routes: CalmDaysRoutes.routes),
          StatefulShellBranch(routes: ClimateRoutes.routes),
          StatefulShellBranch(routes: AboutRoutes.routes),
        ],
      ),
    ],
    // An unknown link opens the live reading.
    onException: (_, _, router) => router.goNamed(OverviewRoutes.overviewName),
  );
  ref.onDispose(router.dispose);
  return router;
});
