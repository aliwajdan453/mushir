import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../shared/titles/models/title_view.dart';
import '../../../shared/titles/providers/title_repository_provider.dart';

part '../../../generated/modules/onboarding/providers/onboarding_picks_provider.g.dart';

@riverpod
Future<List<TitleView>> onboardingPicks(Ref ref, String type) async {
  final repo = await ref.watch(titleRepositoryProvider.future);
  return repo.onboardingPicks(type);
}

@riverpod
Future<List<TitleView>> recentReleases(Ref ref, String type) async {
  final repo = await ref.watch(titleRepositoryProvider.future);
  return repo.recentReleases(type);
}
