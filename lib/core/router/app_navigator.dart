import 'package:go_router/go_router.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'routes.dart';

part '../../generated/core/router/app_navigator.g.dart';

class AppNavigator {
  const AppNavigator(this._router);

  final GoRouter _router;

  Future<void> push(String location, {Object? extra}) =>
      _router.push<void>(location, extra: extra);
}

@Riverpod(keepAlive: true)
AppNavigator appNavigator(Ref ref) =>
    AppNavigator(ref.watch(appRouterProvider));
