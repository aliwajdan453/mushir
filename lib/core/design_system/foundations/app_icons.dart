import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import 'platform_widget.dart';

/// One glyph per platform: SF-style on iOS, rounded Material on Android.
class AppIconData {
  const AppIconData(this.cupertino, this.material);

  final IconData cupertino;
  final IconData material;
}

abstract final class AppIcons {
  static const search = AppIconData(
    CupertinoIcons.search,
    Icons.search_rounded,
  );
  static const clear = AppIconData(
    CupertinoIcons.clear_circled_solid,
    Icons.cancel_rounded,
  );
  static const more = AppIconData(
    CupertinoIcons.ellipsis_vertical,
    Icons.more_vert_rounded,
  );
  static const filter = AppIconData(
    CupertinoIcons.line_horizontal_3_decrease,
    Icons.filter_list_rounded,
  );
  static const filterOff = AppIconData(
    CupertinoIcons.line_horizontal_3_decrease_circle,
    Icons.filter_list_off_rounded,
  );
  static const sort = AppIconData(
    CupertinoIcons.arrow_up_arrow_down,
    Icons.swap_vert_rounded,
  );
  static const check = AppIconData(
    CupertinoIcons.checkmark_alt,
    Icons.check_rounded,
  );
  static const checkCircle = AppIconData(
    CupertinoIcons.checkmark_circle,
    Icons.check_circle_outline_rounded,
  );
  static const close = AppIconData(CupertinoIcons.xmark, Icons.close_rounded);
  static const star = AppIconData(CupertinoIcons.star_fill, Icons.star_rounded);
  static const starOutline = AppIconData(
    CupertinoIcons.star,
    Icons.star_outline_rounded,
  );
  static const back = AppIconData(
    CupertinoIcons.back,
    Icons.arrow_back_rounded,
  );
  static const error = AppIconData(
    CupertinoIcons.exclamationmark_circle,
    Icons.error_outline_rounded,
  );
  static const empty = AppIconData(
    CupertinoIcons.checkmark_seal,
    Icons.done_all_rounded,
  );
  static const movie = AppIconData(CupertinoIcons.film, Icons.movie_outlined);
  static const noResults = AppIconData(
    CupertinoIcons.search,
    Icons.search_off_rounded,
  );
  static const offline = AppIconData(
    CupertinoIcons.wifi_slash,
    Icons.wifi_off_rounded,
  );
  static const hidden = AppIconData(
    CupertinoIcons.eye_slash,
    Icons.visibility_off_outlined,
  );
  static const discover = AppIconData(
    CupertinoIcons.square_stack,
    Icons.style_outlined,
  );
  static const discoverFilled = AppIconData(
    CupertinoIcons.square_stack_fill,
    Icons.style,
  );
  static const library = AppIconData(
    CupertinoIcons.square_grid_2x2,
    Icons.grid_view_outlined,
  );
  static const libraryFilled = AppIconData(
    CupertinoIcons.square_grid_2x2_fill,
    Icons.grid_view_rounded,
  );
  static const myList = AppIconData(
    CupertinoIcons.bookmark,
    Icons.bookmarks_outlined,
  );
  static const myListFilled = AppIconData(
    CupertinoIcons.bookmark_fill,
    Icons.bookmarks_rounded,
  );
  static const askAi = AppIconData(
    CupertinoIcons.sparkles,
    Icons.auto_awesome_outlined,
  );
  static const askAiFilled = AppIconData(
    CupertinoIcons.sparkles,
    Icons.auto_awesome,
  );
  static const expand = AppIconData(
    CupertinoIcons.chevron_down,
    Icons.expand_more_rounded,
  );
  static const arrowUp = AppIconData(
    CupertinoIcons.arrow_up,
    Icons.arrow_upward_rounded,
  );
  static const arrowDown = AppIconData(
    CupertinoIcons.arrow_down,
    Icons.arrow_downward_rounded,
  );
  static const stop = AppIconData(CupertinoIcons.stop_fill, Icons.stop_rounded);
  static const history = AppIconData(
    CupertinoIcons.clock,
    Icons.history_rounded,
  );
  static const watchlist = AppIconData(
    CupertinoIcons.bookmark,
    Icons.bookmark_border_rounded,
  );
  static const watchlistFilled = AppIconData(
    CupertinoIcons.bookmark_fill,
    Icons.bookmark_rounded,
  );
  static const favorite = AppIconData(
    CupertinoIcons.heart,
    Icons.favorite_border_rounded,
  );
  static const favoriteFilled = AppIconData(
    CupertinoIcons.heart_fill,
    Icons.favorite_rounded,
  );
  static const info = AppIconData(
    CupertinoIcons.info,
    Icons.info_outline_rounded,
  );
  static const edit = AppIconData(CupertinoIcons.pencil, Icons.edit_outlined);
  static const trash = AppIconData(
    CupertinoIcons.trash,
    Icons.delete_outline_rounded,
  );
  static const private = AppIconData(
    CupertinoIcons.lock,
    Icons.lock_outline_rounded,
  );
}

class AppIcon extends StatelessWidget {
  const AppIcon(this.icon, {super.key, this.size, this.color});

  final AppIconData icon;
  final double? size;
  final Color? color;

  @override
  Widget build(BuildContext context) => Icon(
    context.isCupertino ? icon.cupertino : icon.material,
    size: size,
    color: color,
  );
}
