import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/domain/uk_time.dart';
import '../../../../core/infrastructure/providers.dart';
import '../../../../core/presentation/theme/app_theme.dart';
import '../../../../core/presentation/utils/format_time.dart';
import '../../../replay/presentation/providers/replay_notifier.dart';
import '../providers/overview_notifier.dart';

enum _Status {
  latest('Latest reading', Icons.check_circle),
  delayed('Delayed', Icons.schedule),
  saved('Could not update', Icons.cloud_off),
  replay('Replay', Icons.history);

  const _Status(this.label, this.icon);

  final String label;
  final IconData icon;
}

/// Which half hour is on screen and how fresh it is, with a refresh button.
class ReadingTime extends ConsumerWidget {
  const ReadingTime({super.key}) : newest = false;

  /// For a page that shows the newest reading wherever the timeline is.
  const ReadingTime.newest({super.key}) : newest = true;

  final bool newest;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reading = ref.watch(overviewProvider);
    final history = reading.value;
    final snapshot = newest
        ? history?.latest
        : ref.watch(selectedSnapshotProvider);
    if (history == null || snapshot == null) return const SizedBox.shrink();

    final colors = AppColors.of(context);
    final live =
        newest || ref.watch(replayProvider.select((r) => r.time == null));
    final status = !live
        ? _Status.replay
        : history.saved
        ? _Status.saved
        : history.isDelayed(ref.watch(clockProvider)())
        ? _Status.delayed
        : _Status.latest;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              status.icon,
              size: 18,
              color: switch (status) {
                _Status.latest => colors.blue,
                _Status.replay => colors.mutedInk,
                _ => colors.warning,
              },
            ),
            const SizedBox(width: 6),
            Flexible(
              fit: FlexFit.tight,
              child: Text(
                status.label,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            IconButton(
              tooltip: 'Refresh',
              onPressed: reading.isLoading
                  ? null
                  : ref.read(overviewProvider.notifier).refresh,
              icon: reading.isLoading
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh),
            ),
          ],
        ),
        Text(
          '${formatUkClock(snapshot.start)} to ${formatUkClock(snapshot.end)}, '
          '${formatDay(toUkTime(snapshot.start))}',
          style: TextStyle(color: colors.mutedInk),
        ),
      ],
    );
  }
}
