import 'package:go_router/go_router.dart';

import '../screens/prices_screen.dart';

abstract final class MarketRoutes {
  static const pricesName = 'prices';

  static List<GoRoute> get routes => [
    GoRoute(
      path: '/prices',
      name: pricesName,
      builder: (_, _) => const PricesScreen(),
    ),
  ];
}
