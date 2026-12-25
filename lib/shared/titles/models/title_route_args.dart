import 'title_view.dart';

class TitleRouteArgs {
  const TitleRouteArgs({required this.heroTag, this.seed});

  final Object heroTag;

  /// List-level data shown at once while the full record loads.
  final TitleView? seed;
}
