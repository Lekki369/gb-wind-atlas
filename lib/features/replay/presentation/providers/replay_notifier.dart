import 'dart:async';

import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../../overview/domain/models/generation_snapshot.dart';
import '../../../overview/presentation/providers/overview_notifier.dart';

/// The half hour on screen. A null [time] follows the newest reading.
typedef Replay = ({DateTime? time, bool playing});

final replayProvider = NotifierProvider<ReplayNotifier, Replay>(
  ReplayNotifier.new,
);

/// The reading that the map, figures and timeline all show.
final selectedSnapshotProvider = Provider<GenerationSnapshot?>((ref) {
  final history = ref.watch(overviewProvider).value;
  final time = ref.watch(replayProvider.select((replay) => replay.time));
  return time == null ? history?.latest : history?.at(time);
});

final class ReplayNotifier extends Notifier<Replay> {
  /// A day passes in about seven seconds.
  static const stepInterval = Duration(milliseconds: 150);

  Timer? _timer;

  @override
  Replay build() {
    ref.onDispose(() => _timer?.cancel());
    return (time: null, playing: false);
  }

  /// Continues from the half hour on screen, or from a week ago if that is
  /// the newest one.
  void play() {
    final snapshots = _snapshots;
    if (state.playing || snapshots.length < 2) return;
    state = (time: state.time ?? snapshots.first.start, playing: true);
    _timer = Timer.periodic(stepInterval, (_) => _advance());
  }

  void pause() => _show(state.time);

  void select(DateTime time) => _show(time);

  void showLatest() => _show(null);

  /// Stops playing. Choosing the newest half hour goes back to following it.
  void _show(DateTime? time) {
    _timer?.cancel();
    final snapshots = _snapshots;
    final newest = snapshots.isEmpty || time == snapshots.last.start;
    state = (time: newest ? null : time, playing: false);
  }

  void _advance() {
    final time = state.time;
    final next = _snapshots
        .where((snapshot) => time != null && snapshot.start.isAfter(time))
        .firstOrNull;
    if (next == null || next == _snapshots.last) return showLatest();
    state = (time: next.start, playing: true);
  }

  List<GenerationSnapshot> get _snapshots =>
      ref.read(overviewProvider).value?.snapshots ?? const [];
}
