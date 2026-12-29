import 'package:go_router/go_router.dart';

import '../screens/about_screen.dart';

abstract final class AboutRoutes {
  static const aboutName = 'about';

  static List<GoRoute> get routes => [
    GoRoute(
      path: '/about',
      name: aboutName,
      builder: (_, _) => const AboutScreen(),
    ),
  ];
}
