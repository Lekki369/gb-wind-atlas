import 'dart:async';

import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../../../core/infrastructure/providers.dart';
import '../../domain/models/generation_history.dart';
import '../../infrastructure/generation_repository.dart';

final generationRepositoryProvider = Provider<GenerationRepository>(
  (ref) => GenerationRepository(
    service: ref.watch(elexonServiceProvider),
    copies: ref.watch(copiesProvider),
    now: ref.watch(clockProvider),
  ),
);

final overviewProvider =
    AsyncNotifierProvider<OverviewNotifier, GenerationHistory>(
      OverviewNotifier.new,
      // The timer and the retry button already repeat the request.
      retry: (_, _) => null,
    );

final class OverviewNotifier extends AsyncNotifier<GenerationHistory> {
  static const refreshInterval = Duration(minutes: 5);

  @override
  Future<GenerationHistory> build() {
    final timer = Timer.periodic(refreshInterval, (_) => refresh());
    final lifecycle = AppLifecycleListener(onResume: refresh);
    ref
      ..onDispose(timer.cancel)
      ..onDispose(lifecycle.dispose);
    return _load();
  }

  /// Loads again while the current reading stays on screen.
  Future<void> refresh() async {
    if (state.isLoading) return;
    state = const AsyncLoading<GenerationHistory>();
    final result = await AsyncValue.guard(_load);
    if (ref.mounted) state = result;
  }

  Future<GenerationHistory> _load() async {
    final result = await ref.read(generationRepositoryProvider).latest();
    return result.fold((failure) => throw failure, (history) => history);
  }
}
