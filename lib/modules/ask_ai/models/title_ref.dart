import 'dart:convert';

/// A catalog title the model was offered, as stored on a turn.
class TitleRef {
  const TitleRef({
    required this.id,
    required this.type,
    required this.title,
    this.year,
  });

  final int id;
  final String type;
  final String title;
  final int? year;

  /// "Title (year)", the line the model sees.
  String get line => year == null ? title : '$title ($year)';

  Map<String, Object?> toJson() => {
    'id': id,
    'type': type,
    'title': title,
    'year': year,
    'candidate': true,
  };

  /// The offered titles in a turn's stored list; other entries are skipped.
  static List<TitleRef> offeredIn(String contextTitles) {
    try {
      return [
        for (final item in jsonDecode(contextTitles) as List<dynamic>)
          if (item is Map<String, dynamic> &&
              item['candidate'] == true &&
              item['id'] is int &&
              item['type'] is String &&
              item['title'] is String)
            TitleRef(
              id: item['id'] as int,
              type: item['type'] as String,
              title: item['title'] as String,
              year: item['year'] as int?,
            ),
      ];
    } catch (_) {
      // A damaged list only means no offered titles.
      return const [];
    }
  }
}
