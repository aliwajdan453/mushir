import 'ask_ai_prompt.dart';
import 'ask_filters.dart';

final _statement = RegExp(
  r"^(?:(?:i|we)\s+(?:have\s+|'ve\s+)?(?:watched|saw|seen|like|love|liked|loved|hate|hated|enjoy|enjoyed|think|thought|just)\b"
  r"|my\s+(?:favou?rite|top|least)\b|(?:that|it|this)\s+(?:was|is)\b"
  r"|(?:thanks|thank|thx|ok|okay|cool|nice|great|lol|wow|hello|hi|hey)\b)",
);
final _askVerb = RegExp(r'\b(?:suggest|recommend)(?:s|ing|ation|ations)?\b');
// "the one you suggested": about an earlier reply, not a new request.
final _pastReply = RegExp(
  r'\b(?:suggested|recommended|gave|mentioned|listed)\b',
);
final _askPhrase = RegExp(
  r'\bwhat (?:should|can|do) i (?:watch|see)\b'
  r'|\bsomething (?:\w+ )?to watch\b'
  r'|\b(?:movies?|films?|shows?|series|tv)\s+like\b'
  r"|\bwhich (?:movies?|films?|shows?|series|one)s? should\b"
  r"|\bwhat(?:'s| is) an? (?:good|great|decent|nice)\b"
  r'|\bis there (?:a|an|any)\b'
  r'|\b(?:got|have|has) any\b'
  r'|\bhow about (?:a|an|some)\b'
  r"|\b(?:i want|i need|i'd like|i would like|i feel like|in the mood for)\b",
);
final _askGoodLike = RegExp(
  r'\b(?:any|good|great|some)\s+(?:\w+\s+){0,3}(?:movies?|films?|series|shows?)\b.*\blike\b',
);
final _factQuestion = RegExp(
  r"^(?:who|when|where|why|how|which|did|does|do|is|was|are|were|what\s+(?:is|was|are|were|happens|happened|does|did)|what's\s+the|tell me|explain|compare|describe|summari[sz]e)\b",
);
final _followUp = RegExp(r'^(?:another|more|again|next|something|one more)\b');
final _wordPattern = RegExp('[a-z0-9]+');
const _followUpWords = 5;

/// True when the message describes what to watch: it asks for titles, or it
/// names a kind or a filter and is neither a question about facts nor a
/// statement about the user. [afterSuggestion] lets a short follow-up count.
bool isSuggestionRequest(String message, {bool afterSuggestion = false}) {
  final text = message.toLowerCase().trim();
  if (_statement.hasMatch(text)) return false;
  if (_factQuestion.hasMatch(text) && _pastReply.hasMatch(text)) return false;
  if (askCountOf(text) != null ||
      _askVerb.hasMatch(text) ||
      _askPhrase.hasMatch(text) ||
      _askGoodLike.hasMatch(text)) {
    return true;
  }
  if (_factQuestion.hasMatch(text)) return false;
  if (askKindOf(text) != AskKind.any || !parseAskFilters(message).isEmpty) {
    return true;
  }
  return afterSuggestion && isFollowUpRequest(text);
}

/// A short "another one" or "something shorter" that builds on the last ask.
bool isFollowUpRequest(String message) {
  final text = message.toLowerCase().trim();
  return _followUp.hasMatch(text) &&
      _wordPattern.allMatches(text).length <= _followUpWords;
}
