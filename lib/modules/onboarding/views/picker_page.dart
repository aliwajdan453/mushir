import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/app_snack.dart';
import '../../../core/design_system/components/empty_state.dart';
import '../../../core/design_system/components/search_field.dart';
import '../../../core/design_system/components/segmented_tabs.dart';
import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_motion.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/design_system/foundations/app_text.dart';
import '../../../core/utils/debouncer.dart';
import '../../../shared/onboarding/view_models/onboarding.dart';
import '../../../shared/titles/models/browse_query.dart';
import '../../../shared/titles/models/title_view.dart';
import '../../../shared/titles/view_models/browse.dart';
import '../../../shared/titles/widgets/poster_grid.dart';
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
  final _debounce = Debouncer(AppMotion.searchDebounce);
  String _type = 'movie';
  String _query = '';
  bool _saving = false;

  // Last lists shown, kept on screen while the next ones load.
  _Lists? _last;
  String? _lastType;

  @override
  void dispose() {
    _debounce.cancel();
    _search.dispose();
    _selection.dispose();
    super.dispose();
  }

  void _onQuery(String text) {
    _debounce.run(() {
      if (mounted) setState(() => _query = text.trim());
    });
  }

  Future<void> _save(Future<void> Function() action) async {
    setState(() => _saving = true);
    try {
      await action();
    } catch (_) {
      if (mounted) {
        showAppSnack(context, 'Could not save your picks. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final searching = _query.isNotEmpty;
    _Lists? lists;
    var failed = false;
    if (searching) {
      final found = ref.watch(
        browseProvider(BrowseQuery(type: _type, query: _query)),
      );
      final page = found.value;
      if (page != null) lists = _Lists(const [], page.titles);
      failed = found.hasError;
    } else {
      final picks = ref.watch(onboardingPicksProvider(_type));
      final recent = ref.watch(recentReleasesProvider(_type));
      // Show the grid only once both lists settled, so it never shifts.
      final settled =
          (picks.hasValue || picks.hasError) &&
          (recent.hasValue || recent.hasError);
      if (settled) {
        final fresh = recent.value ?? const <TitleView>[];
        final seen = {for (final t in fresh) keyOf(t)};
        final rest = [
          for (final t in picks.value ?? const <TitleView>[])
            if (!seen.contains(keyOf(t))) t,
        ];
        if (picks.hasError && fresh.isEmpty) {
          failed = true;
        } else {
          lists = _Lists(fresh, rest);
        }
      }
    }
    if (lists != null) {
      _last = lists;
      _lastType = _type;
    }
    final shown = lists ?? (_lastType == _type ? _last : null);
    final empty = shown != null && shown.recent.isEmpty && shown.rest.isEmpty;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8),
                child: TextButton(
                  key: const ValueKey('onboarding-skip'),
                  onPressed: _saving
                      ? null
                      : () => _save(ref.read(onboardingProvider.notifier).skip),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.ink,
                    minimumSize: const Size(AppSpace.s48, AppSpace.minTarget),
                    textStyle: AppText.label,
                  ),
                  child: const Text('Skip'),
                ),
              ),
            ),
            Expanded(
              child: CustomScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpace.page,
                    ),
                    sliver: SliverList.list(
                      children: [
                        const Text(
                          'Which ones did you like?',
                          style: AppText.largeTitle,
                        ),
                        const SizedBox(height: AppSpace.s8),
                        Text(
                          'Your picks shape what we suggest. They stay on this phone.',
                          style: AppText.body.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: AppSpace.s20),
                        SegmentedTabs<String>(
                          keyPrefix: 'onboarding-type',
                          options: const [
                            SegmentOption('movie', 'Movies'),
                            SegmentOption('tv', 'Shows'),
                          ],
                          selected: _type,
                          onChanged: (value) => setState(() => _type = value),
                        ),
                        const SizedBox(height: AppSpace.s12),
                        SearchField(
                          key: const ValueKey('onboarding-search'),
                          controller: _search,
                          onChanged: _onQuery,
                          hint: _type == 'movie'
                              ? 'Search all movies'
                              : 'Search all shows',
                        ),
                        const SizedBox(height: AppSpace.s16),
                      ],
                    ),
                  ),
                  if (shown == null && failed)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: EmptyState(
                        icon: Icons.wifi_off_rounded,
                        title: 'Could not load titles',
                        message: 'Something went wrong on this phone.',
                        actionLabel: 'Retry',
                        onAction: () {
                          if (searching) {
                            ref.invalidate(browseProvider);
                          } else {
                            ref.invalidate(onboardingPicksProvider);
                            ref.invalidate(recentReleasesProvider);
                          }
                        },
                      ),
                    )
                  else if (shown == null)
                    const PosterGridSkeleton()
                  else if (empty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: EmptyState(
                        icon: Icons.search_off_rounded,
                        title: 'No results',
                        message:
                            'Nothing matches "$_query". Try another title.',
                      ),
                    )
                  else ...[
                    if (shown.recent.isNotEmpty)
                      PickGrid(
                        heading: 'New releases',
                        titles: shown.recent,
                        selection: _selection,
                      ),
                    if (shown.rest.isNotEmpty)
                      PickGrid(
                        heading: searching ? null : 'Highly rated',
                        titles: shown.rest,
                        selection: _selection,
                      ),
                  ],
                ],
              ),
            ),
            ListenableBuilder(
              listenable: _selection,
              builder: (context, _) => SelectionBar(
                count: _selection.count,
                recent: _selection.recent(4),
                saving: _saving,
                onContinue: () => _save(
                  () => ref
                      .read(onboardingProvider.notifier)
                      .complete(_selection.keys),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Lists {
  const _Lists(this.recent, this.rest);

  final List<TitleView> recent;
  final List<TitleView> rest;
}
