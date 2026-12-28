import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../foundations/app_colors.dart';
import '../foundations/app_space.dart';
import '../foundations/app_text.dart';
import '../foundations/platform_widget.dart';
import 'app_bar_material.dart';

const _nativeMiddleInset = 6.0;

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
        _gap * 2,
  );

  // A control fills the bar's height, so it needs room above and below.
  double get _gap => middle == null ? 0 : AppSpace.s8;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return MediaQuery(
      data: media.copyWith(padding: media.padding + EdgeInsets.only(top: _gap)),
      child: ColoredBox(
        color: AppColors.canvas,
        child: Padding(
          padding: EdgeInsets.only(bottom: _gap),
          child: Builder(builder: super.build),
        ),
      ),
    );
  }

  @override
  Widget buildCupertino(BuildContext context) => Padding(
    // Moves the native 16 pt inset to the page margin.
    padding: const EdgeInsets.symmetric(horizontal: AppSpace.s4),
    child: CupertinoNavigationBar(
      transitionBetweenRoutes: false,
      border: null,
      middle: middle != null
          ? Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpace.page - AppSpace.s4 - _nativeMiddleInset,
              ),
              child: middle,
            )
          : title == null
          ? null
          : Text(title!),
      trailing: actions.isEmpty ? null : BarActions(actions),
    ),
  );

  @override
  Widget buildMaterial(BuildContext context) => AppBar(
    centerTitle: true,
    titleSpacing: AppSpace.page,
    backgroundColor: AppColors.canvas,
    title:
        middle ?? (title == null ? null : Text(title!, style: AppText.heading)),
    actions: actions.isEmpty ? null : [BarActions(actions)],
    actionsPadding: const EdgeInsetsDirectional.only(end: AppSpace.page),
  );
}
