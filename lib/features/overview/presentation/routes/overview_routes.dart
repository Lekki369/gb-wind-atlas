import 'package:go_router/go_router.dart';

import '../screens/overview_screen.dart';

abstract final class OverviewRoutes {
  static const overviewName = 'overview';

  /// Query parameter with the ID of the wind farm on screen.
  static const farm = 'farm';

  static List<GoRoute> get routes => [
    GoRoute(
      path: '/',
      name: overviewName,
      builder: (_, state) =>
          OverviewScreen(farmId: state.uri.queryParameters[farm]),
    ),
  ];
}
