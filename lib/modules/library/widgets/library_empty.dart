import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/empty_state.dart';
import '../../../shared/titles/models/browse_query.dart';

/// Empty state matching what the user filtered for.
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
        icon: Icons.search_off_rounded,
        title: 'No results',
        message: 'Nothing matches "$query". Try another title.',
        actionLabel: 'Clear search',
        onAction: onClear,
      );
    }
    if (filter == LibraryFilter.all) {
      return EmptyState(
        icon: Icons.filter_list_off_rounded,
        title: 'No titles here',
        message: 'Nothing in this genre. Try another one.',
        actionLabel: hasGenre ? 'Clear filters' : null,
        onAction: onClear,
      );
    }
    final (icon, title, message) = switch (filter) {
      LibraryFilter.watched => (
        Icons.check_circle_outline_rounded,
        'Nothing watched yet',
        'Titles you mark as watched collect here.',
      ),
      LibraryFilter.rated => (
        Icons.star_outline_rounded,
        'No ratings yet',
        'Rate a title and it will show up here.',
      ),
      _ => (
        Icons.visibility_off_outlined,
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
