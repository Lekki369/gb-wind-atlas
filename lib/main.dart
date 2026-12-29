import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/presentation/theme/app_theme.dart';
import 'core/routing/app_router.dart';

void main() => runApp(const ProviderScope(child: GbWindAtlasApp()));

class GbWindAtlasApp extends ConsumerWidget {
  const GbWindAtlasApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'GB Wind Atlas',
      theme: buildAppTheme(Brightness.light),
      darkTheme: buildAppTheme(Brightness.dark),
      routerConfig: ref.watch(appRouterProvider),
    );
  }
}
