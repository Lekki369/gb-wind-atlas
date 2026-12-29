import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/presentation/widgets/load_failed.dart';
import '../../../replay/presentation/providers/replay_notifier.dart';
import '../../domain/models/generation_snapshot.dart';
import '../providers/overview_notifier.dart';

/// Shows the half hour on screen, or why there is none yet.
class ReadingBuilder extends ConsumerWidget {
  const ReadingBuilder({required this.builder, super.key});

  final Widget Function(GenerationSnapshot snapshot) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapshot = ref.watch(selectedSnapshotProvider);
    if (snapshot != null) return builder(snapshot);
    final reading = ref.watch(overviewProvider);
    if (reading.error case final error? when !reading.isLoading) {
      return LoadFailed(
        error: error,
        onRetry: ref.read(overviewProvider.notifier).refresh,
      );
    }
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 40),
      child: Center(
        child: CircularProgressIndicator(
          semanticsLabel: 'Loading the latest reading',
        ),
      ),
    );
  }
}
