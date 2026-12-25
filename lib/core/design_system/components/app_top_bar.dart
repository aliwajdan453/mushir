import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../foundations/app_colors.dart';
import '../foundations/app_space.dart';
import '../foundations/app_text.dart';
import '../foundations/platform_widget.dart';

/// Bar for screens that do not scroll; use as `Scaffold.appBar`.
class AppTopBar extends PlatformWidget implements PreferredSizeWidget {
  const AppTopBar({
    super.key,
    this.title,
    this.middle,
    this.actions = const [],
  });

  final String? title;
  final Widget? middle;
  final List<Widget> actions;

  @override
  Size get preferredSize => Size.fromHeight(
    (defaultTargetPlatform == TargetPlatform.iOS ? 44 : kToolbarHeight) +
        _topGap,
  );

  // A control fills the bar's height, so it needs room under the status bar.
  double get _topGap => middle == null ? 0 : AppSpace.s8;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return MediaQuery(
      data: media.copyWith(
        padding: media.padding + EdgeInsets.only(top: _topGap),
      ),
      child: Builder(builder: super.build),
    );
  }

  @override
  Widget buildCupertino(BuildContext context) => CupertinoNavigationBar(
    transitionBetweenRoutes: false,
    border: null,
    // The bar insets its middle by 8; this reaches the page margin.
    middle: middle != null
        ? Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12),
            child: middle,
          )
        : title == null
        ? null
        : Text(title!),
    trailing: actions.isEmpty
        ? null
        : Row(mainAxisSize: MainAxisSize.min, children: actions),
  );

  @override
  Widget buildMaterial(BuildContext context) => AppBar(
    centerTitle: true,
    titleSpacing: AppSpace.page,
    backgroundColor: AppColors.canvas,
    title:
        middle ?? (title == null ? null : Text(title!, style: AppText.heading)),
    actions: actions,
  );
}
