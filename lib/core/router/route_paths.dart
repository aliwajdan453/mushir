abstract final class AppRoutePaths {
  static const home = '/';
  static const titlePattern = '/title/:type/:id';

  static const askAiChat = '/ask-ai/chat';
  static const askAiSessions = '/ask-ai/sessions';
  static const askAiSessionPattern = '/ask-ai/sessions/:id';
  static const askAiSessionInfoPattern = '/ask-ai/sessions/:id/info';

  static String askAiSession(int id) => '/ask-ai/sessions/$id';
  static String askAiSessionInfo(int id) => '/ask-ai/sessions/$id/info';
  static String title(String type, int id) => '/title/$type/$id';
}
