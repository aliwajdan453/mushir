import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router/app_navigator.dart';
import '../../../core/router/route_paths.dart';
import '../models/ask_ai_state.dart';
import '../providers/llm_runtime_provider.dart';
import '../view_models/ask_ai.dart';
import '../widgets/ask_ai_stage.dart';

class AskAiPage extends ConsumerStatefulWidget {
  const AskAiPage({super.key});

  @override
  ConsumerState<AskAiPage> createState() => _AskAiPageState();
}

class _AskAiPageState extends ConsumerState<AskAiPage>
    with WidgetsBindingObserver {
  var _checked = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  // The tab is built at app start; the engine waits until it is first shown.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_checked || !Visibility.of(context)) return;
    _checked = true;
    unawaited(
      Future.microtask(ref.read(askAiProvider.notifier).refreshDownloaded),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycle) {
    if (lifecycle == AppLifecycleState.paused) {
      unawaited(ref.read(askAiProvider.notifier).onBackground());
    }
    // Before the first check the engine must stay off.
    if (lifecycle == AppLifecycleState.resumed && _checked) {
      unawaited(ref.read(askAiProvider.notifier).refreshStorage());
    }
  }

  void _openSessions() =>
      ref.read(appNavigatorProvider).push(AppRoutePaths.askAiSessions);

  void _openChat() =>
      ref.read(appNavigatorProvider).push(AppRoutePaths.askAiChat);

  // Only when this tab is on screen and no other page covers it.
  bool get _onScreen =>
      Visibility.of(context) && (ModalRoute.of(context)?.isCurrent ?? true);

  void _onPhase(AskAiPhase? before, AskAiPhase after) {
    final loading = before?.isWorking ?? false;
    if (loading && after == AskAiPhase.ready && _onScreen) _openChat();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(askAiProvider.select((s) => s.phase), _onPhase);
    final state = ref.watch(askAiProvider);
    final model = ref.read(askAiProvider.notifier);
    return AskAiStage(
      state: state,
      models: ref.watch(llmRuntimeProvider).models,
      onModel: model.selectModel,
      onBackend: model.selectBackend,
      onDelete: model.deleteModel,
      onLoad: model.initialize,
      onOpen: _openChat,
      onCancel: model.cancelLoad,
      onUnload: model.unload,
      onHistory: _openSessions,
    );
  }
}
