import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:movies_app/core/design_system/components/shimmer.dart';
import 'package:movies_app/core/images/poster_cache.dart';
import 'package:movies_app/shared/titles/widgets/poster_image.dart';

void main() {
  testWidgets('PosterImage uses posterCache and a Shimmer placeholder', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: SizedBox(
            width: 100,
            height: 150,
            child: PosterImage(path: '/abc.jpg', title: 'T'),
          ),
        ),
      ),
    );
    final img = tester.widget<CachedNetworkImage>(
      find.byType(CachedNetworkImage),
    );
    expect(img.cacheManager, same(posterCache));
    final placeholder = img.placeholder!(
      tester.element(find.byType(SizedBox).first),
      'u',
    );
    expect(placeholder, isA<Shimmer>());
  });

  test('cache keeps posters for 7 days', () {
    expect(posterCache.config.stalePeriod, const Duration(days: 7));
    expect(posterCache.config.maxNrOfCacheObjects, 1000);
    expect(posterCache.config.cacheKey, 'posters');
  });
}
