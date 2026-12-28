import '../../titles/models/title_view.dart';

/// Shown to the user as is; every message is written by hand.
class BackupException implements Exception {
  const BackupException(this.message);

  final String message;

  @override
  String toString() => 'BackupException: $message';
}

class BackupMark {
  const BackupMark({
    required this.id,
    required this.type,
    this.watched = false,
    this.rating,
    this.notInterested = false,
    this.favorite = false,
    this.watchlisted = false,
    this.review,
    this.watchedAt,
    this.updatedAt,
    this.title,
    this.year,
  });

  final int id;
  final String type;
  final bool watched;
  final int? rating;
  final bool notInterested;
  final bool favorite;
  final bool watchlisted;
  final String? review;
  final DateTime? watchedAt;
  final DateTime? updatedAt;

  /// From the catalog, for people reading the file; import ignores them.
  final String? title;
  final int? year;
}

class BackupTurn {
  const BackupTurn({
    required this.createdAt,
    required this.mediaType,
    required this.prompt,
    required this.contextTitles,
    required this.status,
    required this.maxOutputTokens,
    this.request,
    this.actions,
    this.reply = '',
    this.error,
    this.randomSeed,
    this.inputTokens,
    this.outputTokens,
    this.tokensEstimated = false,
    this.ttftMs,
    this.durationMs,
    this.memoryPeakBytes,
  });

  final DateTime createdAt;
  final String mediaType;
  final String prompt;

  /// What the user typed; null in older files.
  final String? request;

  /// The model's saved actions as JSON text; null in older files.
  final String? actions;

  /// Decoded JSON, written back with jsonEncode.
  final Object? contextTitles;
  final String reply;
  final String status;
  final String? error;
  final int maxOutputTokens;
  final int? randomSeed;
  final int? inputTokens;
  final int? outputTokens;
  final bool tokensEstimated;
  final int? ttftMs;
  final int? durationMs;
  final int? memoryPeakBytes;
}

class BackupSession {
  const BackupSession({
    required this.uid,
    required this.startedAt,
    required this.modelId,
    required this.modelFile,
    required this.modelSizeBytes,
    required this.requestedBackend,
    required this.platform,
    required this.osVersion,
    required this.turns,
    this.endedAt,
    this.endReason,
    this.activeBackend,
    this.contextTokens = 0,
    this.downloadMs,
    this.loadMs,
    this.memoryBeforeBytes,
    this.memoryLoadedBytes,
    this.memoryAfterUnloadBytes,
    this.error,
  });

  final String uid;
  final DateTime startedAt;
  final DateTime? endedAt;
  final String? endReason;
  final String modelId;
  final String modelFile;
  final int modelSizeBytes;
  final String requestedBackend;
  final String? activeBackend;
  final int contextTokens;
  final int? downloadMs;
  final int? loadMs;
  final String platform;
  final String osVersion;
  final int? memoryBeforeBytes;
  final int? memoryLoadedBytes;
  final int? memoryAfterUnloadBytes;
  final String? error;
  final List<BackupTurn> turns;
}

/// The whole file in memory.
class BackupData {
  const BackupData({
    required this.exportedAt,
    required this.marks,
    required this.onboardingDone,
    required this.sessions,
  });

  final DateTime exportedAt;
  final List<BackupMark> marks;
  final bool onboardingDone;
  final List<BackupSession> sessions;
}

/// What an import changed.
class BackupResult {
  const BackupResult({
    required this.changedMarks,
    required this.sessions,
    required this.onboardingSet,
  });

  final List<TitleMark> changedMarks;
  final int sessions;

  /// The done flag was written by this import.
  final bool onboardingSet;

  int get marks => changedMarks.length;

  bool get isEmpty => marks == 0 && sessions == 0;
}
