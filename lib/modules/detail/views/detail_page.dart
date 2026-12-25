import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/empty_state.dart';
import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../shared/titles/models/title_view.dart';
import '../providers/title_detail_providers.dart';
import '../widgets/back_button.dart';
import '../widgets/detail_actions.dart';
import '../widgets/detail_credits.dart';
import '../widgets/detail_header.dart';
import '../widgets/detail_list_actions.dart';
import '../widgets/detail_summary.dart';
import '../widgets/related_rail.dart';

class DetailPage extends ConsumerStatefulWidget {
  const DetailPage({
    super.key,
    required this.id,
    required this.type,
    required this.heroTag,
    this.seed,
  });

  final int id;
  final String type;
  final Object heroTag;

  final TitleView? seed;

  @override
  ConsumerState<DetailPage> createState() => _DetailPageState();
}

class _DetailPageState extends ConsumerState<DetailPage> {
  final _scroll = ScrollController();
  final _posterVisible = ValueNotifier<bool>(true);
  double _posterBottom = double.infinity;

  // Hero flights are collected right after a pop, so this must be current.
  void _syncPoster() {
    _posterVisible.value =
        !_scroll.hasClients || _scroll.offset < _posterBottom;
  }

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_syncPoster);
    // A snackbar from the previous screen must not carry over.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ScaffoldMessenger.of(context).clearSnackBars();
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    _posterVisible.dispose();
    super.dispose();
  }

  void _onPop(bool didPop, Object? result) {
    if (didPop) ScaffoldMessenger.of(context).clearSnackBars();
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.id;
    final type = widget.type;
    final detail = ref.watch(titleByIdProvider(id, type));
    final title = detail.value ?? widget.seed;

    final media = MediaQuery.of(context);
    final backdrop = media.size.width * 9 / 16;
    _posterBottom = DetailHeader.posterBottom(media);
    return ListenableBuilder(
      listenable: _scroll,
      builder: (context, child) {
        final past = _scroll.hasClients && _scroll.offset > backdrop - 24;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: past ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light,
          child: child!,
        );
      },
      child: PopScope(
        onPopInvokedWithResult: _onPop,
        child: Scaffold(
          body: Stack(
            children: [
              if (title != null)
                CustomScrollView(
                  controller: _scroll,
                  key: ValueKey('detail-$type-$id'),
                  slivers: [
                    SliverToBoxAdapter(
                      child: DetailHeader(
                        title: title,
                        heroTag: widget.heroTag,
                        posterVisible: _posterVisible,
                      ),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpace.page,
                        AppSpace.s16,
                        AppSpace.page,
                        AppSpace.s48,
                      ),
                      sliver: SliverList.list(
                        children: [
                          DetailSummary(title: title),
                          const SizedBox(height: AppSpace.s20),
                          DetailActions(title: title),
                          DetailCredits(title: title),
                          RelatedRail(id: id, type: type),
                        ],
                      ),
                    ),
                  ],
                )
              else if (detail.hasError || detail.hasValue)
                const SafeArea(
                  child: EmptyState(
                    icon: Icons.movie_outlined,
                    title: 'Title not found',
                    message: 'This title is not in your library.',
                  ),
                )
              else
                const Center(
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.ink,
                  ),
                ),
              Positioned.fill(
                child: DetailBackButton(
                  scroll: _scroll,
                  trailing: title == null
                      ? null
                      : DetailListActions(title: title),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
