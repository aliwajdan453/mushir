import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/app_message.dart';
import '../../../core/design_system/components/app_overlay_bar.dart';
import '../../../core/design_system/components/app_spinner.dart';
import '../../../core/design_system/components/empty_state.dart';
import '../../../core/design_system/foundations/app_icons.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../shared/titles/models/title_view.dart';
import '../providers/title_detail_providers.dart';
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
  final _overArtwork = ValueNotifier<bool>(true);
  final _posterVisible = ValueNotifier<bool>(true);

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_syncScroll);
    // A message from the previous screen must not carry over.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) clearAppMessages(context);
    });
  }

  @override
  void dispose() {
    _scroll.removeListener(_syncScroll);
    _scroll.dispose();
    _overArtwork.dispose();
    _posterVisible.dispose();
    super.dispose();
  }

  double _backdropHeight() => DetailHeader.backdropHeight(
    MediaQuery.sizeOf(context).width,
    MediaQuery.paddingOf(context).top,
  );

  double _revealOffset() {
    final barHeight =
        MediaQuery.paddingOf(context).top +
        AppSpace.minTarget +
        2 * AppSpace.s8;
    return _backdropHeight() - barHeight - AppSpace.s32;
  }

  // Hero flights are collected right after a pop, so the poster flag must be current.
  void _syncScroll() {
    final offset = _scroll.hasClients ? _scroll.offset : 0.0;
    _overArtwork.value = offset <= _revealOffset() + AppSpace.s16;
    _posterVisible.value = offset < _posterBottom();
  }

  double _posterBottom() => DetailHeader.posterBottom(
    MediaQuery.sizeOf(context).width,
    MediaQuery.paddingOf(context).top,
  );

  List<Widget> _actions(TitleView? title) => title == null
      ? const []
      : [
          DetailWatchlistButton(title: title),
          DetailFavoriteButton(title: title),
        ];

  void _onPop(bool didPop, Object? result) {
    if (didPop) clearAppMessages(context);
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.id;
    final type = widget.type;
    final detail = ref.watch(titleByIdProvider(id, type));
    final title = detail.value ?? widget.seed;

    return ValueListenableBuilder<bool>(
      valueListenable: _overArtwork,
      builder: (context, over, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: over && title != null
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
        child: child!,
      ),
      child: PopScope(
        onPopInvokedWithResult: _onPop,
        child: Scaffold(
          body: Stack(
            children: [
              if (title != null)
                _DetailBody(
                  scroll: _scroll,
                  title: title,
                  heroTag: widget.heroTag,
                  posterVisible: _posterVisible,
                )
              else if (detail.hasError || detail.hasValue)
                const SafeArea(
                  child: EmptyState(
                    icon: AppIcons.movie,
                    title: 'Title not found',
                    message: 'This title is not in your library.',
                  ),
                )
              else
                const Center(child: AppSpinner()),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: AppOverlayBar(
                  scroll: _scroll,
                  revealOffset: _revealOffset(),
                  title: title?.title ?? '',
                  actions: _actions(title),
                  statusBarFade: title != null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailBody extends StatelessWidget {
  const _DetailBody({
    required this.scroll,
    required this.title,
    required this.heroTag,
    required this.posterVisible,
  });

  final ScrollController scroll;
  final TitleView title;
  final Object heroTag;
  final ValueListenable<bool> posterVisible;

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      controller: scroll,
      key: ValueKey('detail-${title.type}-${title.id}'),
      slivers: [
        SliverToBoxAdapter(
          child: DetailHeader(
            title: title,
            heroTag: heroTag,
            scroll: scroll,
            posterVisible: posterVisible,
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.page,
            AppSpace.s16,
            AppSpace.page,
            0,
          ),
          sliver: SliverList.list(
            children: [
              DetailSummary(title: title),
              const SizedBox(height: AppSpace.s20),
              DetailActions(title: title),
              DetailCredits(title: title),
            ],
          ),
        ),
        RelatedRail(id: title.id, type: title.type),
        const SliverToBoxAdapter(child: SizedBox(height: AppSpace.s48)),
      ],
    );
  }
}
