import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/app_text_button.dart';
import '../../../core/design_system/components/primary_button.dart';
import '../../../core/design_system/components/size_fade.dart';
import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_motion.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/design_system/foundations/app_springs.dart';
import '../../../core/design_system/foundations/app_text.dart';
import '../models/ask_ai_labels.dart';
import '../models/ask_ai_state.dart';
import '../models/byte_format.dart';
import '../models/llm_types.dart';
import '../models/model_fit.dart';
import 'thinking_indicator.dart';

/// The one action area: it morphs between load, progress and open in place.
class AskAiBottomBar extends StatelessWidget {
  const AskAiBottomBar({
    super.key,
    required this.state,
    required this.model,
    required this.onLoad,
    required this.onOpen,
    required this.onCancel,
    required this.onUnload,
  });

  final AskAiState state;
  final LlmModelInfo model;
  final VoidCallback onLoad;
  final VoidCallback onOpen;
  final VoidCallback onCancel;
  final VoidCallback onUnload;

  bool get _downloaded => state.downloaded.contains(model.id);

  bool get _blocked =>
      !_downloaded && storageShortfall(model, state.freeBytes) > 0;

  /// The line above the action, and whether it warns.
  (String, bool)? _note() {
    if (state.working) {
      return state.waitingForWifi ? (waitingWifiNote, false) : null;
    }
    if (state.phase != AskAiPhase.idle || _downloaded) return null;
    final free = state.freeBytes;
    if (_blocked && free != null) return (lowStorageText(model, free), true);
    return (downloadWifiNote, false);
  }

  @override
  Widget build(BuildContext context) {
    final shown = state.notice;
    // The note above the action already says it.
    final notice = shown == AskAiNotice.lowStorage && _blocked ? null : shown;
    final retry =
        notice == AskAiNotice.downloadFailed ||
        notice == AskAiNotice.loadFailed;
    final note = _note();
    final mode = state.working
        ? 'progress'
        : state.loaded
        ? 'loaded'
        : 'button';
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizeFade(
          child: notice == null
              ? null
              : _NoticeRow(
                  key: const ValueKey('ask-ai-notice-row'),
                  text: askAiNoticeText[notice]!,
                  retry: retry,
                  onRetry: state.canInitialize ? onLoad : null,
                ),
        ),
        SizeFade(
          child: note == null ? null : _Footnote(text: note.$1, warns: note.$2),
        ),
        LayoutBuilder(
          builder: (context, box) {
            final scale = MediaQuery.textScalerOf(context).scale(1);
            final stack = box.maxWidth / scale < _sideBySideWidth;
            return AnimatedSwitcher(
              duration: AppMotion.of(context, AppMotion.medium),
              switchInCurve: AppMotion.overshoot,
              switchOutCurve: AppMotion.curve,
              layoutBuilder: (current, previous) => Stack(
                fit: StackFit.passthrough,
                children: [...previous, ?current],
              ),
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: ScaleTransition(
                  scale: Tween(begin: 0.96, end: 1.0).animate(animation),
                  child: child,
                ),
              ),
              child: KeyedSubtree(
                key: ValueKey(mode),
                child: _Actions(
                  stack: stack,
                  working: state.working,
                  loaded: state.loaded,
                  phase: state.phase,
                  percent: state.downloadPercent,
                  name: model.name,
                  waiting: state.waitingForWifi,
                  loadLabel: _downloaded
                      ? 'Load model'
                      : 'Download and load · ${formatBytes(model.sizeBytes)}',
                  onLoad: state.canInitialize && !_blocked ? onLoad : null,
                  onOpen: onOpen,
                  onCancel: onCancel,
                  onUnload: onUnload,
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _NoticeRow extends StatelessWidget {
  const _NoticeRow({
    super.key,
    required this.text,
    required this.retry,
    required this.onRetry,
  });

  final String text;
  final bool retry;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              key: const ValueKey('ask-ai-notice'),
              style: AppText.callout.copyWith(color: AppColors.danger),
            ),
          ),
          if (retry)
            AppTextButton(
              key: const ValueKey('ask-ai-retry'),
              label: 'Retry',
              emphasized: true,
              onPressed: onRetry,
            ),
        ],
      ),
    );
  }
}

class _Footnote extends StatelessWidget {
  const _Footnote({required this.text, required this.warns});

  final String text;
  final bool warns;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s8),
      child: Text(
        text,
        key: const ValueKey('ask-ai-footnote'),
        textAlign: TextAlign.center,
        style: AppText.footnote.copyWith(
          color: warns ? AppColors.danger : null,
        ),
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({
    required this.stack,
    required this.working,
    required this.loaded,
    required this.phase,
    required this.percent,
    required this.name,
    required this.waiting,
    required this.loadLabel,
    required this.onLoad,
    required this.onOpen,
    required this.onCancel,
    required this.onUnload,
  });

  final bool stack;
  final bool working;
  final bool loaded;
  final AskAiPhase phase;
  final int percent;
  final String name;
  final bool waiting;
  final String loadLabel;
  final VoidCallback? onLoad;
  final VoidCallback onOpen;
  final VoidCallback onCancel;
  final VoidCallback onUnload;

  @override
  Widget build(BuildContext context) {
    if (working) {
      final progress = _Progress(
        key: const ValueKey('ask-ai-progress'),
        phase: phase,
        percent: percent,
        name: name,
        waiting: waiting,
      );
      final cancel = PrimaryButton(
        key: const ValueKey('ask-ai-cancel'),
        label: 'Cancel',
        filled: false,
        onPressed: onCancel,
      );
      return stack
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                progress,
                const SizedBox(height: AppSpace.s8),
                cancel,
              ],
            )
          : Row(
              children: [
                Expanded(child: progress),
                const SizedBox(width: AppSpace.s12),
                cancel,
              ],
            );
    }
    if (loaded) {
      final unload = PrimaryButton(
        key: const ValueKey('ask-ai-unload'),
        label: 'Unload',
        filled: false,
        onPressed: onUnload,
      );
      final open = PrimaryButton(
        key: const ValueKey('ask-ai-primary'),
        label: 'Open chat',
        onPressed: onOpen,
      );
      return stack
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                open,
                const SizedBox(height: AppSpace.s8),
                unload,
              ],
            )
          : Row(
              children: [
                Expanded(child: unload),
                const SizedBox(width: AppSpace.s12),
                Expanded(flex: 2, child: open),
              ],
            );
    }
    return PrimaryButton(
      key: const ValueKey('ask-ai-primary'),
      label: loadLabel,
      onPressed: onLoad,
    );
  }
}

// Narrowest width, at 1x text, where two buttons share the row.
const _sideBySideWidth = 200.0;

/// A filling pill while downloading, a calm indeterminate one while loading.
class _Progress extends StatefulWidget {
  const _Progress({
    super.key,
    required this.phase,
    required this.percent,
    required this.name,
    required this.waiting,
  });

  final AskAiPhase phase;
  final int percent;
  final String name;
  final bool waiting;

  @override
  State<_Progress> createState() => _ProgressState();
}

class _ProgressState extends State<_Progress>
    with SingleTickerProviderStateMixin {
  late final _fill = AnimationController.unbounded(vsync: this);

  bool get _downloading => widget.phase == AskAiPhase.downloading;

  bool get _waiting => _downloading && widget.waiting;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _retarget();
  }

  @override
  void didUpdateWidget(_Progress old) {
    super.didUpdateWidget(old);
    _retarget();
  }

  /// Retargets from the current value and velocity, so it is always interruptible.
  void _retarget() {
    final target = _downloading ? widget.percent / 100 : 0.0;
    if (MediaQuery.disableAnimationsOf(context)) {
      _fill
        ..stop()
        ..value = target;
      return;
    }
    if (_fill.value == target && !_fill.isAnimating) return;
    _fill.animateWith(
      SpringSimulation(AppSprings.settle, _fill.value, target, _fill.velocity),
    );
  }

  @override
  void dispose() {
    _fill.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final label = _waiting
        ? waitingSemantics(widget.percent)
        : _downloading
        ? 'Downloading ${widget.name}, ${widget.percent} percent'
        : 'Loading ${widget.name}';
    return Semantics(
      container: true,
      liveRegion: !_downloading,
      label: label,
      child: Stack(
        children: [
          ExcludeSemantics(
            child: SizedBox(
              height: AppSpace.s48,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(
                  PrimaryButton.radiusOf(context),
                ),
                child: LayoutBuilder(
                  builder: (context, box) => Stack(
                    fit: StackFit.expand,
                    children: [
                      ColoredBox(
                        color: AppColors.fill,
                        child: Center(
                          child: _ProgressLabel(
                            downloading: _downloading,
                            waiting: _waiting,
                            percent: widget.percent,
                            name: widget.name,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                      if (_downloading)
                        AnimatedBuilder(
                          animation: _fill,
                          // The outer Align loosens the Stack's tight width.
                          builder: (context, child) => Align(
                            alignment: Alignment.centerLeft,
                            child: ClipRect(
                              key: const ValueKey('ask-ai-progress-fill'),
                              child: Align(
                                alignment: Alignment.centerLeft,
                                widthFactor: _fill.value.clamp(0.0, 1.0),
                                child: child,
                              ),
                            ),
                          ),
                          child: SizedBox(
                            width: box.maxWidth,
                            height: box.maxHeight,
                            child: ColoredBox(
                              color: AppColors.ink,
                              child: Center(
                                child: _ProgressLabel(
                                  downloading: _downloading,
                                  waiting: _waiting,
                                  percent: widget.percent,
                                  name: widget.name,
                                  color: AppColors.onDark,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          // Its label never changes, so the move to waiting is read once.
          if (_waiting)
            Semantics(
              container: true,
              liveRegion: true,
              label: 'Waiting for Wi-Fi',
              child: const SizedBox.shrink(),
            ),
        ],
      ),
    );
  }
}

class _ProgressLabel extends StatelessWidget {
  const _ProgressLabel({
    required this.downloading,
    required this.waiting,
    required this.percent,
    required this.name,
    required this.color,
  });

  final bool downloading;
  final bool waiting;
  final int percent;
  final String name;
  final Color color;

  @override
  Widget build(BuildContext context) {
    if (!downloading) return ThinkingIndicator(label: 'Loading $name');
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16),
      // The pill keeps its height, so large text shrinks to fit.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          waiting ? waitingText(percent) : 'Downloading $percent%',
          maxLines: 1,
          style: AppText.label.copyWith(
            color: color,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}
