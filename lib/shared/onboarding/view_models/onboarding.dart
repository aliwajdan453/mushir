import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../titles/providers/title_repository_provider.dart';
import '../../titles/view_models/marks.dart';

part '../../../generated/shared/onboarding/view_models/onboarding.g.dart';

const onboardingFlag = 'onboarding_done';

/// True once the user finished or skipped onboarding.
@Riverpod(keepAlive: true)
class Onboarding extends _$Onboarding {
  @override
  Future<bool> build() async {
    final repo = await ref.watch(titleRepositoryProvider.future);
    return await repo.readState(onboardingFlag) != null;
  }

  Future<void> complete(Set<({int id, String type})> picks) async {
    final repo = await ref.read(titleRepositoryProvider.future);
    await repo.markAllWatched(picks, flag: onboardingFlag);
    final changed = [
      for (final pick in picks) await repo.currentMark(pick.id, pick.type),
    ];
    ref.read(marksProvider.notifier).publish(changed);
    state = const AsyncData(true);
  }

  Future<void> skip() async {
    final repo = await ref.read(titleRepositoryProvider.future);
    await repo.writeState(onboardingFlag, '1');
    state = const AsyncData(true);
  }

  /// The flag was written elsewhere (a backup import).
  void markDone() => state = const AsyncData(true);

  /// Shows onboarding again; marks already made are kept.
  Future<void> reset() async {
    final repo = await ref.read(titleRepositoryProvider.future);
    await repo.writeState(onboardingFlag, null);
    state = const AsyncData(false);
  }
}
