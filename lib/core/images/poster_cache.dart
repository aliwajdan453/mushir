import 'package:flutter_cache_manager/flutter_cache_manager.dart';

/// Posters not shown for 7 days are deleted when the cache next cleans up.
final posterCache = CacheManager(
  Config(
    'posters',
    stalePeriod: const Duration(days: 7),
    maxNrOfCacheObjects: 1000,
  ),
);
