import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ProviderListenableSelect;
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../shared/titles/models/title_view.dart';
import '../../../shared/titles/providers/title_repository_provider.dart';
import '../../../shared/titles/view_models/marks.dart';

part '../../../generated/modules/detail/providers/title_detail_providers.g.dart';

@riverpod
Future<TitleView?> titleById(Ref ref, int id, String type) async {
  // Re-reads this one row when its own mark changes; other titles' marks do
  // not rebuild it, and the previous value stays visible meanwhile.
  ref.watch(
    marksProvider.select(
      (batch) => batch.where((m) => m.id == id && m.type == type).firstOrNull,
    ),
  );
  final repo = await ref.watch(titleRepositoryProvider.future);
  return repo.find(id, type);
}

@riverpod
Future<List<RelatedTitle>> relatedTitles(Ref ref, int id, String type) async {
  ref.watch(marksProvider);
  final repo = await ref.watch(titleRepositoryProvider.future);
  return repo.related(id, type);
}
