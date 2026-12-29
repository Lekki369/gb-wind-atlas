import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/presentation/theme/app_theme.dart';
import '../providers/forecast_providers.dart';

/// Says which parts of the page are still loading or could not be loaded.
class MissingParts extends ConsumerWidget {
  const MissingParts({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (:loading, :failed) = ref.watch(forecastPartsProvider);
    if (loading.isEmpty && failed.isEmpty) return const SizedBox.shrink();
    final muted = TextStyle(color: AppColors.of(context).mutedInk);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Wrap(
        spacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (failed.isEmpty) ...[
            const SizedBox.square(
              dimension: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            Text('Loading ${_list(loading)}', style: muted),
          ] else ...[
            Text('Could not load ${_list(failed)}.', style: muted),
            TextButton(
              onPressed: () {
                for (final part in failed) {
                  ref.invalidate(forecastSources[part]!);
                }
              },
              child: const Text('Try again'),
            ),
          ],
        ],
      ),
    );
  }

  static String _list(Set<ForecastPart> parts) {
    final names = [for (final part in parts) part.name];
    if (names.length == 1) return names.single;
    return '${names.take(names.length - 1).join(', ')} and ${names.last}';
  }
}
