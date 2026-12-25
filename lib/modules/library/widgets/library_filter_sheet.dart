import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/app_choice_section.dart';
import '../../../core/design_system/components/app_sheet.dart';
import '../../../core/design_system/components/app_text_button.dart';
import '../../../core/design_system/components/pressable.dart';
import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_icons.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/router/overlay_navigation.dart';
import '../../../shared/titles/models/browse_query.dart';
import '../../../shared/titles/models/genre_labels.dart';

const _sortChoices = [
  AppChoice(BrowseSort.popular, 'Popular'),
  AppChoice(BrowseSort.topRated, 'Top rated'),
  AppChoice(BrowseSort.newest, 'Newest'),
];

Future<void> showLibraryFilterSheet(
  BuildContext context, {
  required String type,
  required int? genreId,
  required BrowseSort sort,
  required ValueChanged<int?> onGenre,
  required ValueChanged<BrowseSort> onSort,
}) {
  return showAppSheet<void>(
    context,
    size: AppSheetSize.large,
    builder: (context, controller) => _FilterSheet(
      controller: controller,
      type: type,
      genreId: genreId,
      sort: sort,
      onGenre: onGenre,
      onSort: onSort,
    ),
  );
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({
    required this.controller,
    required this.type,
    required this.genreId,
    required this.sort,
    required this.onGenre,
    required this.onSort,
  });

  final ScrollController controller;
  final String type;
  final int? genreId;
  final BrowseSort sort;
  final ValueChanged<int?> onGenre;
  final ValueChanged<BrowseSort> onSort;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late int? _genreId = widget.genreId;
  late BrowseSort _sort = widget.sort;

  void _setGenre(int? id) {
    setState(() => _genreId = id);
    widget.onGenre(id);
  }

  void _setSort(BrowseSort value) {
    setState(() => _sort = value);
    widget.onSort(value);
  }

  void _reset() {
    unawaited(HapticFeedback.selectionClick());
    _setGenre(null);
    _setSort(BrowseSort.popular);
  }

  List<AppChoice<int?>> get _genreChoices => [
    const AppChoice(null, 'All genres'),
    for (final id in widget.type == 'tv' ? tvGenreIds : movieGenreIds)
      AppChoice(id, genreLabel(id)),
  ];

  void _done() => context.dismissOverlay<void>();

  @override
  Widget build(BuildContext context) {
    return AppSheetPage(
      title: 'Filter',
      controller: widget.controller,
      leading: AppTextButton(
        key: const ValueKey('filter-reset'),
        label: 'Reset',
        onPressed: _reset,
      ),
      trailing: AppTextButton(
        key: const ValueKey('filter-done'),
        label: 'Done',
        emphasized: true,
        onPressed: _done,
      ),
      slivers: [
        SliverToBoxAdapter(
          child: AppChoiceSection<BrowseSort>(
            keyPrefix: 'sort',
            header: 'Sort',
            choices: _sortChoices,
            selected: _sort,
            onChanged: _setSort,
          ),
        ),
        SliverToBoxAdapter(
          child: AppChoiceSection<int?>(
            keyPrefix: 'genre',
            header: 'Genre',
            choices: _genreChoices,
            selected: _genreId,
            onChanged: _setGenre,
          ),
        ),
      ],
    );
  }
}

class LibraryFilterButton extends StatelessWidget {
  const LibraryFilterButton({
    super.key,
    required this.active,
    required this.onTap,
  });

  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      semanticLabel: active ? 'Filter, active' : 'Filter',
      onTap: onTap,
      child: SizedBox.square(
        dimension: AppSpace.minTarget,
        child: Stack(
          alignment: Alignment.center,
          children: [
            const AppIcon(AppIcons.filter, color: AppColors.ink),
            if (active)
              const Positioned(
                top: AppSpace.s8,
                right: AppSpace.s8,
                child: _ActiveDot(),
              ),
          ],
        ),
      ),
    );
  }
}

class _ActiveDot extends StatelessWidget {
  const _ActiveDot();

  @override
  Widget build(BuildContext context) {
    return const SizedBox.square(
      dimension: AppSpace.s8,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.ink,
          shape: BoxShape.circle,
          border: Border.fromBorderSide(
            BorderSide(color: AppColors.canvas, width: 1.5),
          ),
        ),
      ),
    );
  }
}
