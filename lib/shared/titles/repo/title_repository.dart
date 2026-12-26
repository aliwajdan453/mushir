import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';

import '../../../core/database/app_database.dart';
import '../models/browse_query.dart';
import '../models/suggestion_query.dart';
import '../models/title_match.dart';
import '../models/title_view.dart';
import 'search_query.dart';

const _cardColumns =
    't.id, t.type, t.title, t.original_title, t.overview, t.tagline, '
    't.release_date, t.year, t.runtime, t.seasons, t.episodes, t.status, '
    't.original_language, t.genre_ids, t.poster_path, t.backdrop_path, '
    't.trailer_key, t.vote_average, t.vote_count, '
    'm.watched AS m_watched, m.rating AS m_rating, '
    'm.not_interested AS m_not_interested, m.favorite AS m_favorite, '
    'm.watchlisted AS m_watchlisted, m.review AS m_review';

const _fullColumns =
    '$_cardColumns, t.countries, t.keywords, t.cast_names, t.directors';

const _marksJoin =
    'LEFT JOIN user_marks m ON m.title_id = t.id AND m.type = t.type';

const _unmarked =
    'COALESCE(m.watched, 0) = 0 AND COALESCE(m.not_interested, 0) = 0 '
    'AND COALESCE(m.watchlisted, 0) = 0 AND COALESCE(m.favorite, 0) = 0';

const _notRelatedToDisliked =
    't.id NOT IN (SELECT d.related_id FROM user_marks x '
    'CROSS JOIN catalog.related d ON d.title_id = x.title_id '
    'AND d.type = x.type WHERE x.type = ? AND x.rating <= 2)';

@visibleForTesting
const candidatesSql =
    'SELECT $_cardColumns, SUM(CASE r.source '
    "WHEN 'recommendation' THEN 3.0 ELSE 1.0 END "
    '/ (1.0 + r.position / 10.0)) AS weight '
    'FROM user_marks l '
    'CROSS JOIN catalog.related r '
    'ON r.title_id = l.title_id AND r.type = l.type '
    'JOIN catalog.titles t ON t.id = r.related_id AND t.type = r.type '
    '$_marksJoin '
    'WHERE l.type = ? AND l.watched = 1 '
    'AND (l.rating IS NULL OR l.rating >= 4) '
    'AND r.in_catalog = 1 AND t.vote_count >= 20 '
    'AND t.poster_path IS NOT NULL AND $_unmarked '
    'AND t.id NOT IN (SELECT value FROM json_each(?)) '
    'AND t.id NOT IN (SELECT d.related_id FROM user_marks x '
    'CROSS JOIN catalog.related d ON d.title_id = x.title_id '
    'AND d.type = x.type WHERE x.type = ? AND x.rating <= 2) '
    'GROUP BY t.id ORDER BY weight DESC, t.popularity DESC LIMIT ?';

const _anchoredMax = 30;
const _anchoredMin = 8;
const _anchoredFill = 15;
const _topUpTo = 50;

class TitleRepository {
  TitleRepository(this._db);

  final AppDatabase _db;

  Future<List<TitleView>> browse(
    BrowseQuery query, {
    int limit = 60,
    int offset = 0,
  }) async {
    final statement = browseStatement(
      query,
      limit: limit,
      offset: offset,
      bigGenre: await _isBigGenre(query),
    );
    if (statement == null) return const [];
    final rows = await _db
        .customSelect(statement.sql, variables: statement.variables)
        .get();
    return rows.map(_toView).toList();
  }

  /// The SQL behind [browse]; null when the text has nothing searchable.
  @visibleForTesting
  static ({String sql, List<Variable> variables})? browseStatement(
    BrowseQuery query, {
    int limit = 60,
    int offset = 0,
    bool bigGenre = false,
  }) {
    final match = ftsMatch(query.query);
    if (query.query.trim().isNotEmpty && match == null) return null;

    final vars = <Variable>[];
    final where = <String>['t.type = ?'];
    final String from;

    if (query.filter == LibraryFilter.all) {
      final byYear = query.sort == BrowseSort.newest && match == null
          ? ' INDEXED BY idx_titles_year'
          : '';
      from = 'catalog.titles t$byYear $_marksJoin';
      vars.add(Variable(query.type));
    } else {
      // Drive from the small marks table, then fetch each title by key.
      from =
          'user_marks m CROSS JOIN catalog.titles t '
          'ON t.id = m.title_id AND t.type = m.type';
      vars.add(Variable(query.type));
      where.add(switch (query.filter) {
        LibraryFilter.watched => 'm.watched = 1',
        LibraryFilter.rated => 'm.rating IS NOT NULL',
        LibraryFilter.notInterested => 'm.not_interested = 1',
        LibraryFilter.watchlist => 'm.watchlisted = 1',
        LibraryFilter.favorites => 'm.favorite = 1',
        LibraryFilter.all => '1',
      });
    }

    final oneChar = singleCharSearch(query.query);
    if (oneChar != null) {
      where.add("t.title LIKE ? ESCAPE '\\'");
      vars.add(Variable('${likeEscape(oneChar)}%'));
    } else if (match != null) {
      where.add(
        't.rowid IN (SELECT rowid FROM catalog.titles_fts '
        'WHERE titles_fts MATCH ?)',
      );
      vars.add(Variable(match));
    }
    if (query.genreId != null) {
      // Big genre: walk the sort index and probe; small: list members first.
      where.add(
        bigGenre
            ? 'EXISTS (SELECT 1 FROM catalog.title_genres g WHERE g.type = ? '
                  'AND g.genre_id = ? AND g.title_id = t.id)'
            : 't.id IN (SELECT title_id FROM catalog.title_genres '
                  'WHERE type = ? AND genre_id = ?)',
      );
      vars
        ..add(Variable(query.type))
        ..add(Variable(query.genreId));
    }

    final String order;
    if (oneChar != null) {
      order = 't.popularity DESC, t.rowid';
    } else if (match != null) {
      final text = query.query.trim().toLowerCase();
      order =
          "CASE WHEN lower(t.title) = ? THEN 0 "
          "WHEN lower(t.title) LIKE ? ESCAPE '\\' THEN 1 ELSE 2 END, "
          't.popularity DESC, t.rowid';
      vars
        ..add(Variable(text))
        ..add(Variable('${likeEscape(text)}%'));
    } else {
      order = switch (query.sort) {
        BrowseSort.popular => 't.popularity DESC, t.rowid',
        BrowseSort.recentlyMarked =>
          query.filter == LibraryFilter.all
              ? 't.popularity DESC, t.rowid'
              : 'm.updated_at DESC, t.rowid',
        BrowseSort.topRated => 't.score DESC, t.rowid',
        BrowseSort.newest => 't.year DESC, t.release_date DESC, t.rowid',
      };
      if (query.sort == BrowseSort.newest) {
        where.add("t.vote_count >= 5 AND t.release_date <= date('now')");
      }
    }

    return (
      sql:
          'SELECT $_cardColumns FROM $from WHERE ${where.join(' AND ')} '
          'ORDER BY $order LIMIT ? OFFSET ?',
      variables: [...vars, Variable(limit), Variable(offset)],
    );
  }

  Map<(String, int), int>? _genreSizes;

  Future<bool> _isBigGenre(BrowseQuery query) async {
    if (query.genreId == null) return false;
    // One pass over the genre index, kept for the app's lifetime.
    final sizes = _genreSizes ??= {
      for (final row
          in await _db
              .customSelect(
                'SELECT type, genre_id, COUNT(*) AS n '
                'FROM catalog.title_genres GROUP BY type, genre_id',
              )
              .get())
        (row.read<String>('type'), row.read<int>('genre_id')): row.read<int>(
          'n',
        ),
    };
    return (sizes[(query.type, query.genreId)] ?? 0) > 2000;
  }

  Future<TitleView?> find(int id, String type) async {
    final rows = await _db
        .customSelect(
          'SELECT $_fullColumns FROM catalog.titles t $_marksJoin '
          'WHERE t.id = ? AND t.type = ?',
          variables: [Variable(id), Variable(type)],
        )
        .get();
    return rows.isEmpty ? null : _toView(rows.first, full: true);
  }

  /// One full-text query for all of [queries]; each key that names exactly one
  /// catalog title maps to it. Names are matched exactly, never fuzzily.
  Future<Map<String, TitleView>> matchTitles(
    List<TitleMatchQuery> queries, {
    String? preferType,
  }) async {
    final expressions = <String, String>{};
    for (final query in queries) {
      final words = titleSearchWords(query.title);
      if (words.isEmpty) continue;
      expressions[query.key] =
          '({title original_title} : (${words.map((w) => '"$w"').join(' ')}))';
    }
    if (expressions.isEmpty) return const {};
    final rows = await _db
        .customSelect(
          'SELECT $_cardColumns FROM catalog.titles t $_marksJoin '
          'WHERE t.rowid IN (SELECT rowid FROM catalog.titles_fts '
          'WHERE titles_fts MATCH ?)',
          variables: [Variable(expressions.values.toSet().join(' OR '))],
        )
        .get();
    final candidates = [for (final row in rows) _matchRow(_toView(row))];
    final found = <String, TitleView>{};
    for (final query in queries) {
      if (!expressions.containsKey(query.key)) continue;
      final hit = pickTitleMatch(query, candidates, preferType: preferType);
      if (hit != null) found[query.key] = hit.value;
    }
    return found;
  }

  static MatchRow<TitleView> _matchRow(TitleView view) => MatchRow(
    value: view,
    type: view.type,
    title: view.title,
    originalTitle: view.originalTitle,
    year: view.year,
    votes: view.voteCount,
  );

  /// The titles for [refs] in one query, in the order of [refs].
  Future<List<TitleView>> findMany(List<({int id, String type})> refs) async {
    if (refs.isEmpty) return const [];
    final rows = await _db
        .customSelect(
          'SELECT $_cardColumns FROM catalog.titles t $_marksJoin '
          'WHERE t.id IN (SELECT value FROM json_each(?))',
          variables: [
            Variable(jsonEncode({for (final r in refs) r.id}.toList())),
          ],
        )
        .get();
    final byRef = {
      for (final view in rows.map(_toView)) (view.id, view.type): view,
    };
    return [for (final ref in refs) ?byRef[(ref.id, ref.type)]];
  }

  /// Unseen titles for [query], best first. With an anchor of this kind: its
  /// related titles, then titles related to those, then (only when fewer than
  /// 8 were found) popular ones that share a genre with it. Without: titles
  /// by the user's taste, topped up with popular ones to [_topUpTo].
  Future<List<TitleView>> suggestionCandidates(
    SuggestionQuery query, {
    int limit = 120,
  }) async {
    final filters = _suggestionFilters(query);
    final anchor = query.relatedTo;
    if (anchor != null && anchor.type == query.type) {
      return _anchoredCandidates(query, anchor, filters);
    }
    return _tasteCandidates(query, filters, limit);
  }

  /// Runs [sql] and adds each row not already in [found], keyed by title id.
  Future<void> _addRows(
    Map<int, TitleView> found,
    String sql,
    List<Variable> variables,
  ) async {
    final rows = await _db.customSelect(sql, variables: variables).get();
    for (final row in rows) {
      final view = _toView(row);
      found.putIfAbsent(view.id, () => view);
    }
  }

  Future<List<TitleView>> _anchoredCandidates(
    SuggestionQuery query,
    ({int id, String type}) anchor,
    ({String sql, List<Variable> variables}) filters,
  ) async {
    final found = <int, TitleView>{};
    final from = [Variable(anchor.id), Variable(query.type)];
    await _addRows(
      found,
      'SELECT $_cardColumns FROM catalog.related r '
      'JOIN catalog.titles t ON t.id = r.related_id AND t.type = r.type '
      '$_marksJoin WHERE r.title_id = ? AND r.type = ? AND r.in_catalog = 1 '
      'AND ${filters.sql} '
      "ORDER BY r.source = 'recommendation' DESC, r.position",
      [...from, ...filters.variables],
    );
    final room = _anchoredMax > found.length ? _anchoredMax - found.length : 0;
    if (room > 0) {
      await _addRows(
        found,
        'SELECT $_cardColumns, COUNT(DISTINCT r.title_id) AS links, '
        'SUM(CASE r.source WHEN \'recommendation\' THEN 3.0 ELSE 1.0 END '
        '/ (1.0 + r.position / 10.0)) AS weight '
        'FROM catalog.related r '
        'JOIN catalog.titles t ON t.id = r.related_id AND t.type = r.type '
        '$_marksJoin '
        'WHERE r.type = ? AND r.in_catalog = 1 AND t.vote_count >= 200 '
        'AND r.title_id IN (SELECT related_id FROM catalog.related '
        'WHERE title_id = ? AND type = ? AND in_catalog = 1) '
        'AND ${_sharesGenre('?')} AND ${filters.sql} '
        'GROUP BY t.id ORDER BY links DESC, weight DESC, t.popularity DESC '
        'LIMIT ?',
        [
          Variable(query.type),
          ...from,
          Variable(anchor.id),
          ...filters.variables,
          Variable(room),
        ],
      );
    }
    if (found.length < _anchoredMin) {
      await _addRows(
        found,
        'SELECT $_cardColumns FROM catalog.titles t $_marksJoin '
        'WHERE t.type = ? AND t.vote_count >= 200 '
        'AND ${_sharesGenre('?')} AND ${filters.sql} '
        'ORDER BY t.popularity DESC, t.rowid LIMIT ?',
        [
          Variable(query.type),
          Variable(anchor.id),
          ...filters.variables,
          const Variable(_anchoredFill),
        ],
      );
    }
    return found.values.toList();
  }

  Future<List<TitleView>> _tasteCandidates(
    SuggestionQuery query,
    ({String sql, List<Variable> variables}) filters,
    int limit,
  ) async {
    final found = <int, TitleView>{};
    await _addRows(
      found,
      'SELECT $_cardColumns, SUM(CASE r.source '
      "WHEN 'recommendation' THEN 3.0 ELSE 1.0 END "
      '/ (1.0 + r.position / 10.0)) AS weight '
      'FROM user_marks l '
      'CROSS JOIN catalog.related r '
      'ON r.title_id = l.title_id AND r.type = l.type '
      'JOIN catalog.titles t ON t.id = r.related_id AND t.type = r.type '
      '$_marksJoin '
      'WHERE l.type = ? AND l.watched = 1 '
      'AND (l.rating IS NULL OR l.rating >= 4) '
      'AND r.in_catalog = 1 AND t.vote_count >= 20 AND ${filters.sql} '
      'GROUP BY t.id ORDER BY weight DESC, t.popularity DESC LIMIT ?',
      [Variable(query.type), ...filters.variables, Variable(limit)],
    );
    if (found.length < _topUpTo) {
      await _addRows(
        found,
        'SELECT $_cardColumns FROM catalog.titles t $_marksJoin '
        'WHERE t.type = ? AND t.vote_count >= 200 AND ${filters.sql} '
        'ORDER BY t.popularity DESC, t.rowid LIMIT ?',
        [Variable(query.type), ...filters.variables, const Variable(_topUpTo)],
      );
    }
    return found.values
        .take(found.length < _topUpTo ? _topUpTo : limit)
        .toList();
  }

  /// True when the title shares a genre with the anchor given as the `?`.
  static String _sharesGenre(String anchorId) =>
      'EXISTS (SELECT 1 FROM catalog.title_genres a '
      'JOIN catalog.title_genres b ON b.type = a.type '
      'AND b.genre_id = a.genre_id AND b.title_id = $anchorId '
      'WHERE a.type = t.type AND a.title_id = t.id)';

  /// The rules every suggestion shares, with their variables in order.
  static ({String sql, List<Variable> variables}) _suggestionFilters(
    SuggestionQuery query,
  ) {
    final sql = <String>[
      't.poster_path IS NOT NULL',
      _unmarked,
      't.id NOT IN (SELECT value FROM json_each(?))',
      _notRelatedToDisliked,
    ];
    final anchor = query.relatedTo;
    final left = {
      ...query.exclude,
      if (anchor != null && anchor.type == query.type) anchor.id,
    };
    final vars = <Variable>[
      Variable(jsonEncode(left.toList())),
      Variable(query.type),
    ];
    for (final group in query.genreGroups) {
      sql.add(
        't.id IN (SELECT title_id FROM catalog.title_genres '
        'WHERE type = ? AND genre_id IN (SELECT value FROM json_each(?)))',
      );
      vars
        ..add(Variable(query.type))
        ..add(Variable(jsonEncode(group)));
    }
    if (query.excludedGenres.isNotEmpty) {
      sql.add(
        't.id NOT IN (SELECT title_id FROM catalog.title_genres '
        'WHERE type = ? AND genre_id IN (SELECT value FROM json_each(?)))',
      );
      vars
        ..add(Variable(query.type))
        ..add(Variable(jsonEncode(query.excludedGenres)));
    }
    if (query.yearFrom != null) {
      sql.add('t.year >= ?');
      vars.add(Variable(query.yearFrom));
    }
    if (query.yearTo != null) {
      sql.add('t.year <= ?');
      vars.add(Variable(query.yearTo));
    }
    if (query.maxRuntime != null) {
      sql.add('t.runtime IS NOT NULL AND t.runtime <= ?');
      vars.add(Variable(query.maxRuntime));
    }
    if (query.language != null) {
      sql.add('t.original_language = ?');
      vars.add(Variable(query.language));
    }
    return (sql: sql.join(' AND '), variables: vars);
  }

  /// Recommendations first, then similar; in-catalog titles ahead of the rest.
  Future<List<RelatedTitle>> related(int id, String type) async {
    final rows = await _db
        .customSelect(
          'SELECT r.related_id, r.in_catalog, '
          'COALESCE(t.title, e.title) AS title, '
          'COALESCE(t.year, e.year) AS year, '
          'COALESCE(t.vote_average, e.vote_average) AS vote_average, '
          't.poster_path, m.watched AS m_watched '
          'FROM catalog.related r '
          'LEFT JOIN catalog.titles t ON r.in_catalog = 1 '
          'AND t.id = r.related_id AND t.type = r.type '
          'LEFT JOIN catalog.external_titles e ON r.in_catalog = 0 '
          'AND e.id = r.related_id AND e.type = r.type '
          'LEFT JOIN user_marks m ON m.title_id = r.related_id '
          'AND m.type = r.type '
          'WHERE r.title_id = ? AND r.type = ? '
          "ORDER BY r.source = 'recommendation' DESC, r.position",
          variables: [Variable(id), Variable(type)],
        )
        .get();
    final seen = <int>{};
    final result = <RelatedTitle>[];
    for (final row in rows) {
      final title = row.read<String?>('title');
      final relatedId = row.read<int>('related_id');
      if (title == null || !seen.add(relatedId)) continue;
      result.add(
        RelatedTitle(
          id: relatedId,
          type: type,
          title: title,
          year: row.read<int?>('year'),
          voteAverage: row.read<double?>('vote_average'),
          posterPath: row.read<String?>('poster_path'),
          inCatalog: row.read<bool>('in_catalog'),
          watched: row.read<bool?>('m_watched') ?? false,
        ),
      );
    }
    // Dart's sort is not stable, so partition instead.
    return [
      ...result.where((r) => r.inCatalog),
      ...result.where((r) => !r.inCatalog),
    ];
  }

  Future<List<TitleView>> onboardingPicks(String type) async {
    final rows = await _db
        .customSelect(
          'SELECT $_cardColumns FROM catalog.titles t $_marksJoin '
          'WHERE t.type = ? AND t.vote_average >= 8 AND t.vote_count >= 200 '
          'AND t.poster_path IS NOT NULL '
          'ORDER BY t.vote_count DESC, t.rowid',
          variables: [Variable(type)],
        )
        .get();
    return rows.map(_toView).toList();
  }

  /// Recent releases with a poster, most popular first.
  Future<List<TitleView>> recentReleases(
    String type, {
    int limit = 18,
    DateTime? now,
  }) async {
    final at = now ?? DateTime.now();
    final today = at.toIso8601String().substring(0, 10);
    final rows = await _db
        .customSelect(
          'SELECT $_cardColumns FROM catalog.titles t $_marksJoin '
          'WHERE t.type = ? AND t.poster_path IS NOT NULL '
          'AND t.release_date <= ? AND t.year >= ? '
          'ORDER BY t.popularity DESC, t.rowid LIMIT ?',
          variables: [
            Variable(type),
            Variable(today),
            Variable(at.year - 1),
            Variable(limit),
          ],
        )
        .get();
    return rows.map(_toView).toList();
  }

  /// Unseen titles linked from liked ones (watched, unrated or 4+), best first.
  Future<List<TitleView>> candidatesFor({
    required String type,
    int limit = 30,
    Set<int> exclude = const {},
  }) async {
    final rows = await _db
        .customSelect(
          candidatesSql,
          variables: [
            Variable(type),
            Variable(jsonEncode(exclude.toList())),
            Variable(type),
            Variable(limit),
          ],
        )
        .get();
    return rows.map(_toView).toList();
  }

  Future<List<TitleView>> popularUnseen({
    required String type,
    required int limit,
    Set<int> exclude = const {},
  }) async {
    final rows = await _db
        .customSelect(
          'SELECT $_cardColumns FROM catalog.titles t $_marksJoin '
          'WHERE t.type = ? AND t.poster_path IS NOT NULL AND $_unmarked '
          'AND t.id NOT IN (SELECT value FROM json_each(?)) '
          'ORDER BY t.popularity DESC, t.rowid LIMIT ?',
          variables: [
            Variable(type),
            Variable(jsonEncode(exclude.toList())),
            Variable(limit),
          ],
        )
        .get();
    return rows.map(_toView).toList();
  }

  Future<TitleMark> currentMark(int id, String type) async {
    final row =
        await (_db.select(_db.userMarks)
              ..where((m) => m.titleId.equals(id) & m.type.equals(type)))
            .getSingleOrNull();
    return TitleMark(
      id: id,
      type: type,
      watched: row?.watched ?? false,
      rating: row?.rating,
      notInterested: row?.notInterested ?? false,
      favorite: row?.favorite ?? false,
      watchlisted: row?.watchlisted ?? false,
      review: row?.review,
    );
  }

  Future<void> setWatched(int id, String type, bool value) => _write(
    id,
    type,
    watched: Value(value),
    notInterested: value ? const Value(false) : const Value.absent(),
    watchlisted: value ? const Value(false) : const Value.absent(),
  );

  Future<void> setRating(int id, String type, int? rating) {
    if (rating != null && (rating < 1 || rating > 5)) return Future.value();
    if (rating == null) return _write(id, type, rating: const Value(null));
    return _write(
      id,
      type,
      rating: Value(rating),
      watched: const Value(true),
      notInterested: const Value(false),
      watchlisted: const Value(false),
    );
  }

  Future<void> setFavorite(int id, String type, bool value) => _write(
    id,
    type,
    favorite: Value(value),
    notInterested: value ? const Value(false) : const Value.absent(),
  );

  Future<void> setWatchlisted(int id, String type, bool value) async {
    if (value) {
      final mark = await currentMark(id, type);
      if (mark.watched) return;
    }
    await _write(
      id,
      type,
      watchlisted: Value(value),
      notInterested: value ? const Value(false) : const Value.absent(),
    );
  }

  /// Rating and review in one write; blank review is stored as null.
  Future<void> rateAndReview(
    int id,
    String type, {
    required int? rating,
    required String? review,
  }) {
    if (rating != null && (rating < 1 || rating > 5)) return Future.value();
    final text = review?.trim();
    final stored = Value<String?>(text == null || text.isEmpty ? null : text);
    if (rating == null) {
      return _write(id, type, rating: const Value(null), review: stored);
    }
    return _write(
      id,
      type,
      rating: Value(rating),
      review: stored,
      watched: const Value(true),
      notInterested: const Value(false),
      watchlisted: const Value(false),
    );
  }

  Future<void> setNotInterested(int id, String type, bool value) => _write(
    id,
    type,
    notInterested: Value(value),
    watched: value ? const Value(false) : const Value.absent(),
    rating: value ? const Value(null) : const Value.absent(),
    favorite: value ? const Value(false) : const Value.absent(),
    watchlisted: value ? const Value(false) : const Value.absent(),
  );

  Future<void> restore(TitleMark mark) => _write(
    mark.id,
    mark.type,
    watched: Value(mark.watched),
    rating: Value(mark.rating),
    notInterested: Value(mark.notInterested),
    favorite: Value(mark.favorite),
    watchlisted: Value(mark.watchlisted),
    review: Value(mark.review),
  );

  /// Marks every pick watched, keeping ratings, and stores [flag] atomically.
  Future<void> markAllWatched(
    Iterable<({int id, String type})> picks, {
    required String flag,
  }) {
    return _db.transaction(() async {
      for (final pick in picks) {
        await _write(
          pick.id,
          pick.type,
          watched: const Value(true),
          notInterested: const Value(false),
          watchlisted: const Value(false),
        );
      }
      await writeState(flag, '1');
    });
  }

  /// Merges backed-up rows keeping their own dates; the newer updatedAt wins,
  /// and a tie or a missing date keeps the row already here. Returns the rows
  /// written.
  Future<List<TitleMark>> mergeMarks(Iterable<UserMark> incoming) {
    return _db.transaction(() async {
      final local = {
        for (final row in await _db.select(_db.userMarks).get())
          (row.titleId, row.type): row,
      };
      final written = <(int, String), UserMark>{};
      for (final row in incoming) {
        final key = (row.titleId, row.type);
        final mine = local[key];
        final newer = row.updatedAt;
        final wins =
            mine == null ||
            (newer != null &&
                (mine.updatedAt == null || newer.isAfter(mine.updatedAt!)));
        if (!wins) continue;
        local[key] = row;
        written[key] = row;
      }
      await _db.batch(
        (batch) => batch.insertAll(_db.userMarks, [
          for (final row in written.values) row.toCompanion(false),
        ], mode: InsertMode.insertOrReplace),
      );
      return [
        for (final row in written.values)
          TitleMark(
            id: row.titleId,
            type: row.type,
            watched: row.watched,
            rating: row.rating,
            notInterested: row.notInterested,
            favorite: row.favorite,
            watchlisted: row.watchlisted,
            review: row.review,
          ),
      ];
    });
  }

  Future<String?> readState(String key) async {
    final row = await (_db.select(
      _db.appState,
    )..where((s) => s.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  Future<void> writeState(String key, String? value) async {
    if (value == null) {
      await (_db.delete(_db.appState)..where((s) => s.key.equals(key))).go();
      return;
    }
    await _db
        .into(_db.appState)
        .insertOnConflictUpdate(
          AppStateCompanion.insert(key: key, value: value),
        );
  }

  /// Writes only the given columns; absent ones keep the row's values.
  Future<void> _write(
    int id,
    String type, {
    Value<bool> watched = const Value.absent(),
    Value<int?> rating = const Value.absent(),
    Value<bool> notInterested = const Value.absent(),
    Value<bool> favorite = const Value.absent(),
    Value<bool> watchlisted = const Value.absent(),
    Value<String?> review = const Value.absent(),
  }) async {
    final now = DateTime.now();
    final becomesWatched = watched.present && watched.value;
    Value<DateTime?> watchedAt = const Value.absent();
    if (becomesWatched) {
      final existing =
          await (_db.select(_db.userMarks)
                ..where((m) => m.titleId.equals(id) & m.type.equals(type)))
              .getSingleOrNull();
      if (existing?.watchedAt == null) watchedAt = Value(now);
    }
    await _db
        .into(_db.userMarks)
        .insertOnConflictUpdate(
          UserMarksCompanion(
            titleId: Value(id),
            type: Value(type),
            watched: watched,
            rating: rating,
            notInterested: notInterested,
            favorite: favorite,
            watchlisted: watchlisted,
            review: review,
            watchedAt: watchedAt,
            updatedAt: Value(now),
          ),
        );
  }

  TitleView _toView(QueryRow row, {bool full = false}) {
    return TitleView(
      id: row.read<int>('id'),
      type: row.read<String>('type'),
      title: row.read<String>('title'),
      originalTitle: row.read<String?>('original_title'),
      overview: row.read<String>('overview'),
      tagline: row.read<String?>('tagline'),
      releaseDate: row.read<String?>('release_date'),
      year: row.read<int?>('year'),
      runtime: row.read<int?>('runtime'),
      seasons: row.read<int?>('seasons'),
      episodes: row.read<int?>('episodes'),
      status: row.read<String?>('status'),
      originalLanguage: row.read<String>('original_language'),
      genreIds: [
        for (final g in jsonDecode(row.read<String>('genre_ids')) as List)
          g as int,
      ],
      posterPath: row.read<String?>('poster_path'),
      backdropPath: row.read<String?>('backdrop_path'),
      trailerKey: row.read<String?>('trailer_key'),
      voteAverage: row.read<double?>('vote_average'),
      voteCount: row.read<int>('vote_count'),
      cast: full ? _split(row.read<String>('cast_names')) : const [],
      directors: full ? _split(row.read<String>('directors')) : const [],
      keywords: full ? _split(row.read<String>('keywords')) : const [],
      countries: full ? _countries(row.read<String>('countries')) : const [],
      watched: row.read<bool?>('m_watched') ?? false,
      rating: row.read<int?>('m_rating'),
      notInterested: row.read<bool?>('m_not_interested') ?? false,
      favorite: row.read<bool?>('m_favorite') ?? false,
      watchlisted: row.read<bool?>('m_watchlisted') ?? false,
      review: row.read<String?>('m_review'),
    );
  }
}

List<String> _split(String value) =>
    value.isEmpty ? const [] : value.split(', ');

List<String> _countries(String value) =>
    value.isEmpty ? const [] : value.split(',');
