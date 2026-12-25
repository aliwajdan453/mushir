import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:movies_app/providers/catalog.dart';
import 'package:movies_app/ui/common/debouncer.dart';
import 'package:movies_app/ui/common/empty_state.dart';
import 'package:movies_app/ui/common/poster_grid.dart';
import 'package:movies_app/ui/common/search_field.dart';
import 'package:movies_app/ui/common/segmented_tabs.dart';
import 'package:movies_app/ui/common/snack.dart';
import 'package:movies_app/ui/onboarding/pick_grid.dart';
import 'package:movies_app/ui/onboarding/pick_selection.dart';
import 'package:movies_app/ui/onboarding/selection_bar.dart';
import 'package:movies_app/ui/theme.dart';

class OnboardingPage extends ConsumerStatefulWidget {
  const OnboardingPage({super.key});

  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  final _selection = PickSelection();
  final _search = TextEditingController();
  final _debounce = Debouncer(AppMotion.searchDebounce);
  String _type = 'movie';
  String _query = '';
  bool _saving = false;

  // Last list shown, kept on screen while the next one loads.
  List<TitleView>? _lastTitles;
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
    final AsyncValue<List<TitleView>> active = searching
        ? ref
              .watch(browseProvider(BrowseQuery(type: _type, query: _query)))
              .whenData((page) => page.titles)
        : ref.watch(onboardingPicksProvider(_type));
    final fresh = active.value;
    if (fresh != null) {
      _lastTitles = fresh;
      _lastType = _type;
    }
    final titles = fresh ?? (_lastType == _type ? _lastTitles : null);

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
                          'What have you already watched?',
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
                  if (titles == null && active.hasError)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: EmptyState(
                        icon: Icons.wifi_off_rounded,
                        title: 'Could not load titles',
                        message: 'Something went wrong on this phone.',
                        actionLabel: 'Retry',
                        onAction: () => searching
                            ? ref.invalidate(browseProvider)
                            : ref.invalidate(onboardingPicksProvider),
                      ),
                    )
                  else if (titles == null)
                    const PosterGridSkeleton()
                  else if (titles.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: EmptyState(
                        icon: Icons.search_off_rounded,
                        title: 'No results',
                        message:
                            'Nothing matches "$_query". Try another title.',
                      ),
                    )
                  else
                    PickGrid(titles: titles, selection: _selection),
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
