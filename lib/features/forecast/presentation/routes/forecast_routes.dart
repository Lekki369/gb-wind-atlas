import 'package:go_router/go_router.dart';

import '../screens/forecast_screen.dart';

abstract final class ForecastRoutes {
  static const forecastName = 'forecast';

  static List<GoRoute> get routes => [
    GoRoute(
      path: '/forecast',
      name: forecastName,
      builder: (_, _) => const ForecastScreen(),
    ),
  ];
}
