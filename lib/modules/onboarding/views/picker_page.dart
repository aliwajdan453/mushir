import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/app_message.dart';
import '../../../core/design_system/components/app_sliver_page.dart';
import '../../../core/design_system/components/app_text_button.dart';
import '../../../core/design_system/components/empty_state.dart';
import '../../../core/design_system/components/search_field.dart';
import '../../../core/design_system/components/segmented_tabs.dart';
import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_icons.dart';
import '../../../core/design_system/foundations/app_motion.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/design_system/foundations/app_text.dart';
import '../../../core/utils/debouncer.dart';
import '../../../shared/onboarding/view_models/onboarding.dart';
import '../../../shared/titles/models/browse_query.dart';
import '../../../shared/titles/view_models/browse.dart';
import '../../../shared/titles/widgets/poster_grid.dart';
import '../models/pick_lists.dart';
import '../models/pick_selection.dart';
import '../providers/onboarding_picks_provider.dart';
import '../widgets/pick_grid.dart';
import '../widgets/selection_bar.dart';

class PickerPage extends ConsumerStatefulWidget {
  const PickerPage({super.key});

  @override
  ConsumerState<PickerPage> createState() => _PickerPageState();
}

class _PickerPageState extends ConsumerState<PickerPage> {
  final _selection = PickSelection();
  final _search = TextEditingController();
  final _scroll = ScrollController();
  final _debounce = Debouncer(AppMotion.searchDebounce);
  final _saving = ValueNotifier(false);
  late final Listenable _barState = Listenable.merge([_selection, _saving]);
  String _type = 'movie';
  String _query = '';

  // Last lists shown, kept on screen while the next ones load.
  PickLists? _last;
  String? _lastType;

  @override
  void dispose() {
    _debounce.cancel();
    _search.dispose();
    _scroll.dispose();
    _selection.dispose();
    _saving.dispose();
    super.dispose();
  }

  // The controls are pinned, so new results may arrive while scrolled down.
  void _showTop() {
    if (_scroll.hasClients && _scroll.offset > 0) _scroll.jumpTo(0);
  }

  void _selectType(String value) {
    setState(() => _type = value);
    _showTop();
  }

  void _onQuery(String text) {
    _debounce.run(() {
      if (!mounted) return;
      setState(() => _query = text.trim());
      _showTop();
    });
  }

  Future<void> _skip() => _save(ref.read(onboardingProvider.notifier).skip);

  Future<void> _continue() => _save(
    () => ref.read(onboardingProvider.notifier).complete(_selection.keys),
  );

  Future<void> _save(Future<void> Function() action) async {
    _saving.value = true;
    try {
      await action();
    } catch (_) {
      if (mounted) {
        showAppMessage(context, 'Could not save your picks. Please try again.');
      }
    } finally {
      if (mounted) _saving.value = false;
    }
  }

  void _retry() {
    if (_query.isNotEmpty) {
      ref.invalidate(browseProvider);
    } else {
      ref.invalidate(onboardingPicksProvider);
      ref.invalidate(recentReleasesProvider);
    }
  }

  PickResult _result() {
    if (_query.isNotEmpty) {
      final found = ref.watch(
        browseProvider(BrowseQuery(type: _type, query: _query)),
      );
      return PickResult.search(found.value?.titles, failed: found.hasError);
    }
    return PickResult.browse(
      ref.watch(onboardingPicksProvider(_type)),
      ref.watch(recentReleasesProvider(_type)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final result = _result();
    final fresh = result.lists;
    if (fresh != null) {
      _last = fresh;
      _lastType = _type;
    }
    final shown = fresh ?? (_lastType == _type ? _last : null);

    return Scaffold(
      extendBody: true,
      bottomNavigationBar: ListenableBuilder(
        listenable: _barState,
        builder: (context, _) => SelectionBar(
          count: _selection.count,
          recent: _selection.recent(4),
          saving: _saving.value,
          onContinue: _continue,
        ),
      ),
      body: AppSliverPage(
        controller: _scroll,
        actions: [_SkipButton(saving: _saving, onSkip: _skip)],
        intro: const _Intro(),
        pinned: _Controls(
          type: _type,
          onType: _selectType,
          search: _search,
          onQuery: _onQuery,
        ),
        slivers: [
          _Results(
            shown: shown,
            failed: result.failed,
            query: _query,
            selection: _selection,
            onRetry: _retry,
          ),
        ],
      ),
    );
  }
}

class _SkipButton extends StatelessWidget {
  const _SkipButton({required this.saving, required this.onSkip});

  final ValueNotifier<bool> saving;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: saving,
    builder: (context, busy, _) => AppTextButton(
      key: const ValueKey('onboarding-skip'),
      label: 'Skip',
      onPressed: busy ? null : onSkip,
    ),
  );
}

class _Results extends StatelessWidget {
  const _Results({
    required this.shown,
    required this.failed,
    required this.query,
    required this.selection,
    required this.onRetry,
  });

  final PickLists? shown;
  final bool failed;
  final String query;
  final PickSelection selection;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final lists = shown;
    if (lists == null && failed) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: _AboveBar(
          child: EmptyState(
            icon: AppIcons.offline,
            title: 'Could not load titles',
            message: 'Something went wrong on this phone.',
            actionLabel: 'Retry',
            onAction: onRetry,
          ),
        ),
      );
    }
    if (lists == null) return const PosterGridSkeleton();
    if (lists.isEmpty) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: _AboveBar(
          child: EmptyState(
            icon: AppIcons.noResults,
            title: 'No results',
            message: 'Nothing matches "$query". Try another title.',
          ),
        ),
      );
    }
    return SliverMainAxisGroup(
      slivers: [
        if (lists.recent.isNotEmpty)
          PickGrid(
            heading: 'New releases',
            titles: lists.recent,
            selection: selection,
          ),
        if (lists.rest.isNotEmpty)
          PickGrid(
            heading: query.isEmpty ? 'Highly rated' : null,
            titles: lists.rest,
            selection: selection,
          ),
      ],
    );
  }
}

class _Intro extends StatelessWidget {
  const _Intro();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.fromLTRB(AppSpace.page, 0, AppSpace.page, AppSpace.s20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Which ones did you like?', style: AppText.largeTitle),
        SizedBox(height: AppSpace.s8),
        _Subtitle(),
      ],
    ),
  );
}

class _Subtitle extends StatelessWidget {
  const _Subtitle();

  @override
  Widget build(BuildContext context) => Text(
    'Your picks shape what we suggest. They stay on this phone.',
    style: AppText.body.copyWith(color: AppColors.textSecondary),
  );
}

class _Controls extends StatelessWidget {
  const _Controls({
    required this.type,
    required this.onType,
    required this.search,
    required this.onQuery,
  });

  final String type;
  final ValueChanged<String> onType;
  final TextEditingController search;
  final ValueChanged<String> onQuery;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      AppSpace.page,
      AppSpace.s8,
      AppSpace.page,
      AppSpace.s8,
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SegmentedTabs<String>(
          keyPrefix: 'onboarding-type',
          options: const [
            SegmentOption('movie', 'Movies'),
            SegmentOption('tv', 'Shows'),
          ],
          selected: type,
          onChanged: onType,
        ),
        const SizedBox(height: AppSpace.s12),
        SearchField(
          key: const ValueKey('onboarding-search'),
          controller: search,
          onChanged: onQuery,
          hint: type == 'movie' ? 'Search all movies' : 'Search all shows',
        ),
      ],
    ),
  );
}

/// Keeps a centred state clear of the selection bar.
class _AboveBar extends StatelessWidget {
  const _AboveBar({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
    child: child,
  );
}
