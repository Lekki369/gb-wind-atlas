import 'package:go_router/go_router.dart';

import '../screens/calm_days_screen.dart';

abstract final class CalmDaysRoutes {
  static const calmDaysName = 'calm-days';

  static List<GoRoute> get routes => [
    GoRoute(
      path: '/calm-days',
      name: calmDaysName,
      builder: (_, _) => const CalmDaysScreen(),
    ),
  ];
}
