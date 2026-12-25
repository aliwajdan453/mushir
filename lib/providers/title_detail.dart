import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ProviderListenableSelect;
import 'package:movies_app/data/title_view.dart';
import 'package:movies_app/providers/app_providers.dart';
import 'package:movies_app/providers/marks.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part '../generated/providers/title_detail.g.dart';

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
