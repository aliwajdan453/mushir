import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../app/app_gate.dart';
import '../../modules/ask_ai/views/chat_page.dart';
import '../../modules/ask_ai/views/session_detail_page.dart';
import '../../modules/ask_ai/views/session_info_page.dart';
import '../../modules/ask_ai/views/sessions_page.dart';
import '../../modules/detail/views/detail_page.dart';
import '../../shared/titles/models/title_route_args.dart';
import '../design_system/components/poster_page.dart';
import 'route_paths.dart';

part '../../generated/core/router/routes.g.dart';

const _titleTypes = {'movie', 'tv'};

GoRoute titleRoute() => GoRoute(
  path: AppRoutePaths.titlePattern,
  redirect: (context, state) {
    final type = state.pathParameters['type'];
    final id = int.tryParse(state.pathParameters['id'] ?? '');
    return _titleTypes.contains(type) && id != null ? null : AppRoutePaths.home;
  },
  pageBuilder: (context, state) {
    final type = state.pathParameters['type']!;
    final id = int.parse(state.pathParameters['id']!);
    final args = state.extra is TitleRouteArgs
        ? state.extra! as TitleRouteArgs
        : null;
    return PosterPage<void>(
      key: state.pageKey,
      name: state.name,
      child: DetailPage(
        id: id,
        type: type,
        heroTag: args?.heroTag ?? 'title-$type-$id',
        seed: args?.seed,
      ),
    );
  },
);

GoRoute chatRoute() => GoRoute(
  path: AppRoutePaths.askAiChat,
  builder: (context, state) => const ChatPage(),
);

GoRoute sessionsRoute() => GoRoute(
  path: AppRoutePaths.askAiSessions,
  builder: (context, state) => const SessionsPage(),
);

String? _homeUnlessIntId(BuildContext context, GoRouterState state) =>
    int.tryParse(state.pathParameters['id'] ?? '') == null
    ? AppRoutePaths.home
    : null;

GoRoute sessionRoute() => GoRoute(
  path: AppRoutePaths.askAiSessionPattern,
  redirect: _homeUnlessIntId,
  builder: (context, state) =>
      SessionDetailPage(id: int.parse(state.pathParameters['id']!)),
);

GoRoute sessionInfoRoute() => GoRoute(
  path: AppRoutePaths.askAiSessionInfoPattern,
  redirect: _homeUnlessIntId,
  builder: (context, state) =>
      SessionInfoPage(id: int.parse(state.pathParameters['id']!)),
);

@Riverpod(keepAlive: true)
GoRouter appRouter(Ref ref) {
  final router = GoRouter(
    routes: [
      GoRoute(
        path: AppRoutePaths.home,
        builder: (context, state) => const AppGate(),
      ),
      titleRoute(),
      chatRoute(),
      sessionsRoute(),
      sessionRoute(),
      sessionInfoRoute(),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
}
