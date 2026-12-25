import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/empty_state.dart';
import '../../../core/design_system/foundations/app_icons.dart';
import '../../../shared/titles/models/browse_query.dart';

class LibraryEmpty extends StatelessWidget {
  const LibraryEmpty({
    super.key,
    required this.filter,
    required this.query,
    required this.hasGenre,
    required this.onClear,
  });

  final LibraryFilter filter;
  final String query;
  final bool hasGenre;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    if (query.isNotEmpty) {
      return EmptyState(
        icon: AppIcons.noResults,
        title: 'No results',
        message: 'Nothing matches "$query". Try another title.',
        actionLabel: 'Clear search',
        onAction: onClear,
      );
    }
    if (filter == LibraryFilter.all ||
        filter == LibraryFilter.watchlist ||
        filter == LibraryFilter.favorites) {
      return EmptyState(
        icon: AppIcons.filterOff,
        title: 'No titles here',
        message: 'Nothing in this genre. Try another one.',
        actionLabel: hasGenre ? 'Clear filters' : null,
        onAction: onClear,
      );
    }
    final (icon, title, message) = switch (filter) {
      LibraryFilter.watched => (
        AppIcons.checkCircle,
        'Nothing watched yet',
        'Titles you mark as watched collect here.',
      ),
      LibraryFilter.rated => (
        AppIcons.starOutline,
        'No ratings yet',
        'Rate a title and it will show up here.',
      ),
      _ => (
        AppIcons.hidden,
        'Nothing passed on',
        'Titles you are not interested in collect here.',
      ),
    };
    return EmptyState(
      icon: icon,
      title: title,
      message: message,
      actionLabel: hasGenre ? 'Clear filters' : null,
      onAction: onClear,
    );
  }
}
