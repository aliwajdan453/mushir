import 'package:flutter/foundation.dart' show debugPrint;

import '../../../shared/titles/models/genre_labels.dart';
import '../../../shared/titles/models/title_match.dart';
import '../../../shared/titles/models/title_view.dart';
import '../../../shared/titles/repo/title_repository.dart';
import '../models/ai_action.dart';
import '../models/ask_ai_prompt.dart';
import '../models/ask_filters.dart';
import '../models/candidate_match.dart';
import '../models/chat_dislikes.dart';
import '../models/llm_types.dart';
import '../models/reply_parts.dart';
import '../models/search_args.dart';
import '../models/search_merge.dart';
import '../models/search_result.dart';
import '../models/taste_sentence.dart';
import '../models/text_cut.dart';
import '../models/title_ref.dart';
import 'candidate_finder.dart';

const searchToolName = 'search_catalog';
const detailsToolName = 'get_title_details';
const _maxCalls = 3;
const _maxUnknown = 2;
const _plotChars = 600;
const _reviewChars = 300;
const _castShown = 6;
const _commonNames = {
  'dark', 'heat', 'love', 'life', 'home', 'house', 'night', 'day', 'man', //
  'woman', 'war', 'fire', 'water', 'light', 'game', 'money', 'time', 'power',
  'story', 'girl', 'boy', 'blood', 'death', 'world', 'city', 'king', 'run',
};

/// One short or everyday word: it may appear in a reply by chance.
bool _isCommonName(String name) =>
    !name.contains(' ') && (name.length <= 4 || _commonNames.contains(name));

Map<String, Object?> _string(String description) => {
  'type': 'string',
  'description': description,
};

Map<String, Object?> _number(String description) => {
  'type': 'integer',
  'description': description,
};

/// The functions the model may call; kept small, as the model reads them in
/// every chat.
final List<LlmTool> askAiTools = List.unmodifiable([
  LlmTool(
    name: searchToolName,
    description: 'Search the movie and TV catalog. All fields are optional.',
    parameters: {
      'type': 'object',
      'properties': {
        'kind': {
          'type': 'string',
          'enum': ['movie', 'tv'],
        },
        'genres': {
          'type': 'array',
          'items': {'type': 'string', 'enum': askGenreNames},
        },
        'exclude_genres': {
          'type': 'array',
          'items': {'type': 'string'},
          'description': 'Genres to avoid.',
        },
        'person': _string('Actor or director.'),
        'similar_to': _string('A title to find more like.'),
        'keywords': {
          'type': 'array',
          'items': {'type': 'string'},
          'description': 'Themes, up to 5.',
        },
        'language': {'type': 'string', 'enum': askLanguageNames},
        'year_from': _number('Earliest year.'),
        'year_to': _number('Latest year.'),
        'max_minutes': _number('Longest runtime in minutes.'),
        'count': _number('How many titles to suggest, 1 to 10.'),
      },
    },
  ),
  LlmTool(
    name: detailsToolName,
    description: 'Get the plot, cast and your rating of one title.',
    parameters: {
      'type': 'object',
      'properties': {
        'title': _string('The title.'),
        'year': _number('Release year, if known.'),
      },
      'required': ['title'],
    },
  ),
]);

/// Runs the model's calls against the catalog for one chat: remembers what
/// was searched and offered, and records one action per call.
class AskAiToolbox {
  AskAiToolbox(this._repo, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final TitleRepository _repo;
  final DateTime Function() _now;

  /// Titles the replies of this chat already named, so they are not offered again.
  final suggested = <TitleKey>{};

  /// The filters of the last search that found titles, for follow-ups.
  AskFilters filters = AskFilters.none;

  /// Told after every change of [actions], while the turn is live.
  void Function(List<AiAction> actions)? onActions;

  /// Told when [offered] grew.
  void Function(List<TitleRef> offered)? onOffered;

  final _actions = <AiAction>[];
  final _offered = <TitleRef>[];
  var _request = '';
  var _asked = '';
  var _dislikes = Dislikes.none;
  var _statementOnly = false;
  var _kind = AskKind.any;
  var _limit = 30;
  var _followUp = false;
  final _said = StringBuffer();
  SearchResult? _result;
  var _unknown = 0;
  var _calls = 0;
  var _resolved = false;
  var _readsTaste = false;
  var _cancelled = false;

  /// The message only says what the user dislikes; nothing is asked yet.
  bool get dislikeOnly => _statementOnly;

  List<AiAction> get actions => List.unmodifiable(_actions);

  /// The titles the model was shown or asked about this turn.
  List<TitleRef> get offered => List.unmodifiable(_offered);

  /// A search this turn finished, with or without titles.
  bool get searchResolved => _resolved;

  /// [followUp]: the request builds on the last search ("another one").
  void beginTurn({
    required String request,
    required String kind,
    required bool followUp,
    int limit = 30,
    bool readsTaste = false,
  }) {
    _request = request;
    final reading = readDislikes(request);
    _dislikes = _dislikes.after(reading);
    _asked = reading.stripped;
    _statementOnly = reading.onlyStatement;
    _readsTaste = readsTaste;
    _kind = kind;
    _limit = limit;
    _followUp = followUp;
    _said.writeln(request);
    _result = null;
    _unknown = 0;
    _calls = 0;
    _resolved = false;
    _cancelled = false;
    _actions.clear();
    _offered.clear();
  }

  /// The turn ended early: a running call is failed, and late results are
  /// ignored.
  void cancel() {
    _cancelled = true;
    for (var i = 0; i < _actions.length; i++) {
      if (_actions[i].outcome == AiActionOutcome.running) {
        _actions[i] = _actions[i].copyWith(
          outcome: AiActionOutcome.failed,
          note: 'Stopped',
        );
      }
    }
  }

  /// The handler for the model's calls; it never throws.
  Future<Map<String, Object?>> call(
    String name,
    Map<String, Object?> args,
  ) async {
    if (_cancelled) return {'error': 'Stopped.'};
    if (_calls >= _maxCalls) {
      return {'error': 'Too many calls. Answer with what you have.'};
    }
    _calls++;
    try {
      return switch (name) {
        searchToolName => await _search(args),
        detailsToolName => await _details(args),
        _ => _unknownCall(name),
      };
    } catch (error) {
      debugPrint('Ask AI call $name failed: $error');
      return {'error': 'The call failed. Answer without it.'};
    }
  }

  Map<String, Object?> _unknownCall(String name) {
    _unknown++;
    return {'error': 'Unknown function $name.'};
  }

  /// The search the model should have made, from the word rules; null when it
  /// fails.
  Future<SearchResult?> searchForApp() async {
    _unknown = 0;
    final filters = _requestFilters();
    return _runSearch(
      kind: _kind,
      filters: filters,
      count: resolvedSuggestionCount(_request, _kind),
      byApp: true,
      note: AiAction.fallbackNote,
    );
  }

  /// Remembers the titles [reply] names, so the next search leaves them out.
  void noteSuggested(String reply) {
    for (final part in splitReply(reply)) {
      if (part is! ReplyEntry) continue;
      final match = mapSuggestedTitle(part.title, _offered);
      if (match != null) suggested.add((id: match.id, type: match.type));
    }
  }

  /// Why the reply must be asked for again, or null: a search found titles
  /// and the reply is empty, or names only titles that were not offered.
  String? retryReason(String reply) {
    if ((_result?.count ?? 0) == 0) return null;
    if (reply.trim().isEmpty) return 'Model gave no answer, asked again';
    final named = [
      for (final part in splitReply(reply))
        if (part is ReplyEntry) part.title,
    ];
    final ignored =
        named.isNotEmpty &&
        named.every((t) => mapToCandidate(t, _offered) == null);
    if (ignored) return 'Reply ignored the list, asked again';
    return _mentionsOffered(reply)
        ? null
        : 'Reply named no titles, asked again';
  }

  bool _mentionsOffered(String reply) {
    final words = ' ${normalizeTitle(reply)} ';
    final lower = reply.toLowerCase();
    for (final t in _offered) {
      final name = normalizeTitle(t.title);
      if (name.isEmpty || !words.contains(' $name ')) continue;
      if (!_isCommonName(name) || _marked(lower, t)) return true;
    }
    return false;
  }

  /// Written with its year, in quotes or in bold, so it is not just a word.
  bool _marked(String lower, TitleRef t) {
    final name = RegExp.escape(t.title.toLowerCase());
    final year = t.year == null ? '' : '|$name\\s*[(\\[]${t.year}[)\\]]';
    return RegExp('["“*_]\\s*$name\\s*["”*_]$year').hasMatch(lower);
  }

  /// The last search's titles alone, to ask the model again.
  SearchResult? get titlesOnly => _result?.titlesOnly();

  /// Records on the search that the reply had to be asked for again.
  void noteRetry(String text) {
    final i = _actions.lastIndexWhere(
      (a) => a.type == AiAction.searchType && a.outcome == AiActionOutcome.done,
    );
    if (i < 0 || _cancelled) return;
    final was = _actions[i].note;
    _actions[i] = _actions[i].copyWith(
      note: was == null ? text : '$was. $text',
    );
    onActions?.call(actions);
  }

  /// The model keeps calling functions that do not exist.
  bool get giveUp => _unknown >= _maxUnknown;

  AskFilters _requestFilters() {
    final asked = parseAskFilters(_asked, now: _now());
    return _followUp ? asked.over(filters) : asked;
  }

  Future<Map<String, Object?>> _search(Map<String, Object?> raw) async {
    if (_statementOnly) {
      final what = [..._dislikes.themes, ..._dislikes.genres].join(' and ');
      return {
        'note':
            'The user only said what they dislike and asked for nothing yet. '
            'Do not suggest titles. Say you will avoid $what, and ask what '
            'they would like to watch.',
      };
    }
    final done = _actions.any(
      (a) => a.type == AiAction.searchType && a.outcome == AiActionOutcome.done,
    );
    if (done) {
      return {
        'note': 'You already searched. Use the titles you have and answer.',
      };
    }
    final merged = mergeSearch(
      model: cleanSearchArgs(raw, now: _now()),
      request: _asked,
      said: _said.toString(),
      turnKind: _kind,
      previous: _followUp ? filters : null,
      now: _now(),
    );
    final result = await _runSearch(
      kind: merged.kind,
      filters: merged.filters,
      count: merged.count,
      byApp: merged.byApp,
      note: merged.note,
      modelArgs: merged.modelArgs,
    );
    if (result == null) {
      return {'error': 'The search failed. Answer without it.'};
    }
    return result.toJson();
  }

  /// A failing profile read only leaves the sentence out.
  Future<String?> _profile(String kind) async {
    try {
      return tasteSentence(await _repo.tasteProfile(), kind, request: _request);
    } catch (error) {
      debugPrint('Ask AI could not read the taste profile: $error');
      return null;
    }
  }

  Future<SearchResult?> _runSearch({
    required String kind,
    required AskFilters filters,
    required int count,
    required bool byApp,
    String? note,
    Map<String, Object?>? modelArgs,
  }) async {
    final clock = Stopwatch()..start();
    final used = filters.avoiding(
      genres: _dislikes.genres.toList(),
      keywords: _dislikes.keywords,
    );
    final index = _start(
      AiAction(
        type: AiAction.searchType,
        args: {
          ...searchArgsOf(kind: kind, filters: used, count: count),
          if (_dislikes.themes.isNotEmpty)
            'avoiding': _dislikes.themes.toList(),
          'model': ?modelArgs,
        },
        byApp: byApp,
        note: note,
      ),
    );
    try {
      final found = await CandidateFinder(_repo)
          .find(kind: kind, filters: used, suggested: suggested, limit: _limit);
      final taste = found.titles.isEmpty || !_readsTaste
          ? (<TitleView>[], <TitleView>[], null as String?)
          : await (
              _repo.likedTitles(),
              _repo.reviewedTitles(),
              _profile(kind),
            ).wait;
      if (_cancelled) return null;
      final result = buildSearchResult(
        titles: found.titles,
        pick: count,
        answerFormat: askAiPickLine(count),
        limit: _limit,
        because: found.because,
        profile: taste.$3,
        liked: taste.$1,
        reviewed: taste.$2,
        notes: _notes(found, used),
      );
      final shown = found.titles.take(result.count).toList();
      final refs = [for (final t in shown) _ref(t)];
      _offer(refs);
      _resolved = true;
      _result = result;
      if (shown.isNotEmpty) this.filters = filters;
      final person = found.unknownPerson;
      _finish(
        index,
        outcome: shown.isEmpty ? AiActionOutcome.empty : AiActionOutcome.done,
        count: result.count,
        titles: [for (final r in refs) r.line],
        relaxed: found.relaxed,
        note: note ?? (person == null ? null : 'No title lists $person'),
        clock: clock,
      );
      return result;
    } catch (error) {
      debugPrint('Ask AI search failed: $error');
      _finish(
        index,
        outcome: AiActionOutcome.failed,
        note: 'The search failed',
        clock: clock,
      );
      return null;
    }
  }

  List<String> _notes(CandidateResult found, AskFilters used) {
    final person = found.unknownPerson;
    final like = used.like;
    final exact = found.exactCount;
    final themes = _dislikes.themes;
    return [
      if (themes.isNotEmpty)
        'Titles with ${themes.join(' and ')} were left out, as the user asked.',
      if (found.titles.isEmpty)
        'Nothing in the catalog matches. Tell the user.'
      else if (found.relaxed.isNotEmpty)
        _relaxedNote(found.relaxed, exact),
      if (person != null)
        'No title in the catalog lists "$person", so that name was ignored.',
      if (found.likeNotFound && like != null)
        '"$like" is not in the catalog. Tell the user.',
    ];
  }

  String _relaxedNote(List<String> relaxed, int exact) {
    final first = exact > 0
        ? 'The first $exact match every filter.'
        : 'None match every filter.';
    return 'Few titles matched everything, so these filters were dropped: '
        '${relaxed.join(', ')}. $first';
  }

  Future<Map<String, Object?>> _details(Map<String, Object?> raw) async {
    final clean = cleanDetailsArgs(raw, now: _now());
    final title = clean.title;
    final clock = Stopwatch()..start();
    final index = _start(
      AiAction(
        type: AiAction.detailsType,
        args: {'title': ?title, 'year': ?clean.year},
      ),
    );
    if (title == null) {
      _finish(
        index,
        outcome: AiActionOutcome.failed,
        note: 'No title given',
        clock: clock,
      );
      return {'error': 'Give the title.'};
    }
    try {
      final matches = await _repo.matchTitles(
        [TitleMatchQuery(key: 'title', title: title, year: clean.year)],
        preferType: _kind == AskKind.any ? null : _kind,
        mostVoted: true,
      );
      final hit = matches['title'];
      final full = hit == null ? null : await _repo.find(hit.id, hit.type);
      if (_cancelled) return {'error': 'Stopped.'};
      if (full == null) {
        _finish(index, outcome: AiActionOutcome.empty, clock: clock);
        return {'error': 'not in the catalog'};
      }
      final ref = _ref(full);
      _offer([ref]);
      _finish(
        index,
        outcome: AiActionOutcome.done,
        titles: [ref.line],
        clock: clock,
      );
      return _detailsOf(full);
    } catch (error) {
      debugPrint('Ask AI details failed: $error');
      _finish(
        index,
        outcome: AiActionOutcome.failed,
        note: 'The lookup failed',
        clock: clock,
      );
      return {'error': 'The lookup failed. Answer without it.'};
    }
  }

  Map<String, Object?> _detailsOf(TitleView t) => {
    'title': t.title,
    'year': ?t.year,
    'type': t.type,
    'plot': cutAtWord(t.overview, _plotChars),
    'genres': t.genreIds.map(genreLabel).toList(),
    if (t.type == 'tv') ...{'seasons': ?t.seasons, 'episodes': ?t.episodes},
    if (t.type != 'tv') 'minutes': ?t.runtime,
    if (t.directors.isNotEmpty) 'directors': t.directors,
    if (t.cast.isNotEmpty) 'cast': t.cast.take(_castShown).toList(),
    'your_rating': ?t.rating,
    if ((t.review ?? '').trim().isNotEmpty)
      'your_review': cutAtWord(t.review!, _reviewChars),
  };

  TitleRef _ref(TitleView t) =>
      TitleRef(id: t.id, type: t.type, title: t.title, year: t.year);

  void _offer(List<TitleRef> refs) {
    for (final ref in refs) {
      if (!_offered.any((o) => o.id == ref.id && o.type == ref.type)) {
        _offered.add(ref);
      }
    }
    onOffered?.call(offered);
  }

  int _start(AiAction action) {
    if (_cancelled) return -1;
    _actions.add(action);
    onActions?.call(actions);
    return _actions.length - 1;
  }

  void _finish(
    int index, {
    required AiActionOutcome outcome,
    required Stopwatch clock,
    int? count,
    List<String>? titles,
    List<String>? relaxed,
    String? note,
  }) {
    if (_cancelled || index < 0) return;
    _actions[index] = _actions[index].copyWith(
      outcome: outcome,
      count: count,
      titles: titles,
      relaxed: relaxed,
      note: note,
      durationMs: clock.elapsedMilliseconds,
    );
    onActions?.call(actions);
  }
}
