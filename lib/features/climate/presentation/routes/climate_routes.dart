import 'package:go_router/go_router.dart';

import '../screens/el_nino_screen.dart';

abstract final class ClimateRoutes {
  static const elNinoName = 'el-nino';

  static List<GoRoute> get routes => [
    GoRoute(
      path: '/el-nino',
      name: elNinoName,
      builder: (_, _) => const ElNinoScreen(),
    ),
  ];
}
