import '../../../core/router/app_navigator.dart';
import '../../../core/router/route_paths.dart';
import '../models/title_route_args.dart';
import '../models/title_view.dart';

extension OpenTitle on AppNavigator {
  Future<void> openTitle({
    required int id,
    required String type,
    required Object heroTag,
    TitleView? seed,
  }) => push(
    AppRoutePaths.title(type, id),
    extra: TitleRouteArgs(heroTag: heroTag, seed: seed),
  );
}
