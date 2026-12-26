import 'package:flutter_test/flutter_test.dart';
import 'package:movies_app/modules/ask_ai/models/suggestion_request.dart';

const _requests = [
  'Suggest 5 movies',
  'recommend something',
  'What should I watch tonight?',
  'something to watch',
  'any good series like Severance',
  'movies like Heat',
  'A scary Korean movie',
  'Something short and funny',
  '90s action',
  'korean thrillers',
  'I want a comedy',
  'I need something to cry to, a good drama',
  "I'd like a romantic movie",
  'I feel like a thriller',
  "I'm in the mood for a western",
  'Find me a good film',
  'Give me a good series',
  'Show me a good film',
  'any comedies?',
  'got any horror?',
  "What's a good movie for kids",
  'which movie should I watch',
  'is there a good Turkish series',
  'Any good documentaries?',
  'How about a sci-fi movie?',
  'a funny animated film',
  'crime shows from the 2000s',
  'Hindi movies',
  'anything new and scary',
  'Japanese series please',
  'do you have any good war films',
  'a movie like Dune',
  'Not too scary, a family movie',
];

const _others = [
  'Who directed Inception?',
  'When did Heat come out?',
  'Where can I watch it?',
  'Why is the ending so sad?',
  'How long is Dune?',
  'Which of those is the shortest?',
  'Did Heat win an Oscar?',
  'Does it have a sequel?',
  'Is Dark scary?',
  'Was it a movie or a series?',
  'Are there sequels?',
  'What is Heat about?',
  'What happens at the end?',
  'What does the title mean?',
  'Tell me more about the first one',
  'Tell me about that horror movie',
  'Explain the ending',
  'Compare Heat and Collateral',
  'Do you know Heat?',
  'Do you remember that movie?',
  'I watched Heat yesterday',
  'I saw a great horror movie',
  'I like comedies',
  'I love Korean movies',
  'I hate scary movies',
  'My favourite movie is Heat',
  'My favorite director is Denis Villeneuve',
  'That was a great movie',
  'Thanks for the movie suggestion',
  'Thank you',
  'I like Denis Villeneuve',
  'Hello',
  'ok cool',
  'another one',
];

void main() {
  test('messages that describe what to watch are requests', () {
    for (final text in _requests) {
      expect(isSuggestionRequest(text), isTrue, reason: text);
    }
  });

  test('questions about facts and statements about the user are not', () {
    for (final text in _others) {
      expect(isSuggestionRequest(text), isFalse, reason: text);
    }
    expect(_requests.length + _others.length, greaterThanOrEqualTo(40));
  });

  test('a short follow-up counts only after a request', () {
    expect(isSuggestionRequest('another one', afterSuggestion: true), isTrue);
    expect(isSuggestionRequest('more', afterSuggestion: true), isTrue);
    expect(
      isSuggestionRequest('something shorter', afterSuggestion: true),
      isTrue,
    );
    expect(
      isSuggestionRequest('Which of those is shortest?', afterSuggestion: true),
      isFalse,
    );
    expect(isFollowUpRequest('Tell me more about the first one'), isFalse);
  });
}
