import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_space.dart';
import 'app_text.dart';

const _scheme = ColorScheme.light(
  primary: AppColors.ink,
  primaryContainer: AppColors.fill,
  onPrimaryContainer: AppColors.ink,
  secondary: AppColors.ink,
  onSecondary: AppColors.surface,
  secondaryContainer: AppColors.fill,
  onSecondaryContainer: AppColors.ink,
  tertiary: AppColors.ink,
  onTertiary: AppColors.surface,
  tertiaryContainer: AppColors.fill,
  onTertiaryContainer: AppColors.ink,
  error: AppColors.danger,
  onSurfaceVariant: AppColors.textSecondary,
  surfaceContainerLowest: AppColors.surface,
  surfaceContainerLow: AppColors.canvas,
  surfaceContainer: AppColors.canvas,
  surfaceContainerHigh: AppColors.fill,
  surfaceContainerHighest: AppColors.fill,
  outline: AppColors.textSecondary,
  outlineVariant: AppColors.hairline,
  shadow: AppColors.ink,
  scrim: AppColors.ink,
  inverseSurface: AppColors.ink,
  onInverseSurface: AppColors.surface,
  inversePrimary: AppColors.surface,
  surfaceTint: Colors.transparent,
);

final _cupertinoTheme = NoDefaultCupertinoThemeData(
  brightness: Brightness.light,
  primaryColor: AppColors.ink,
  scaffoldBackgroundColor: AppColors.canvas,
  barBackgroundColor: AppColors.barBackground,
  textTheme: CupertinoTextThemeData(
    primaryColor: AppColors.ink,
    textStyle: AppText.body,
    actionTextStyle: AppText.body,
    navTitleTextStyle: AppText.headline,
    navLargeTitleTextStyle: AppText.largeTitle.copyWith(fontSize: 34),
    navActionTextStyle: AppText.body,
    tabLabelTextStyle: AppText.caption.copyWith(fontSize: 10),
  ),
);

ThemeData buildAppTheme() {
  final platform = defaultTargetPlatform;
  final ios = platform == TargetPlatform.iOS;
  const expressive = StyleVariant.material3Expressive;
  return ThemeData(
    platform: platform,
    fontFamily: 'PlusJakartaSans',
    useMaterial3: true,
    scaffoldBackgroundColor: AppColors.canvas,
    colorScheme: _scheme,
    cupertinoOverrideTheme: _cupertinoTheme,
    dividerColor: Colors.transparent,
    splashFactory: ios ? NoSplash.splashFactory : null,
    highlightColor: ios ? Colors.transparent : null,
    filledButtonTheme: ios
        ? null
        : const FilledButtonThemeData(variant: expressive),
    textButtonTheme: ios
        ? null
        : const TextButtonThemeData(variant: expressive),
    outlinedButtonTheme: ios
        ? null
        : const OutlinedButtonThemeData(variant: expressive),
    floatingActionButtonTheme: ios
        ? null
        : const FloatingActionButtonThemeData(variant: expressive),
    loadingIndicatorTheme: const LoadingIndicatorThemeData(
      color: AppColors.ink,
    ),
    textTheme: const TextTheme(
      headlineLarge: AppText.largeTitle,
      titleLarge: AppText.title,
      titleMedium: AppText.headline,
      bodyLarge: AppText.body,
      bodyMedium: AppText.callout,
      bodySmall: AppText.footnote,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.canvas,
      foregroundColor: AppColors.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      systemOverlayStyle: SystemUiOverlayStyle.dark,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      height: 64,
      indicatorColor: AppColors.fill,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => AppText.caption.copyWith(
          color: states.contains(WidgetState.selected)
              ? AppColors.ink
              : AppColors.textSecondary,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          size: 26,
          color: states.contains(WidgetState.selected)
              ? AppColors.ink
              : AppColors.textSecondary,
        ),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.ink,
      contentTextStyle: AppText.callout.copyWith(color: AppColors.onDark),
      actionTextColor: AppColors.onDark,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.control),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.control),
      ),
      textStyle: AppText.callout,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      titleTextStyle: AppText.heading,
      contentTextStyle: AppText.body,
    ),
  );
}
