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

  Widget _primary() {
    if (state.working) {
      return _Progress(
        key: const ValueKey('ask-ai-progress'),
        phase: state.phase,
        percent: state.downloadPercent,
        name: model.name,
      );
    }
    if (state.loaded) {
      return PrimaryButton(
        key: const ValueKey('ask-ai-primary'),
        label: 'Open chat',
        onPressed: onOpen,
      );
    }
    final downloaded = state.downloaded.contains(model.id);
    return PrimaryButton(
      key: const ValueKey('ask-ai-primary'),
      label: downloaded
          ? 'Load model'
          : 'Download and load · ${formatBytes(model.sizeBytes)}',
      onPressed: state.phase == AskAiPhase.idle ? onLoad : null,
    );
  }

  Widget? _secondary() {
    if (state.working) {
      return AppTextButton(
        key: const ValueKey('ask-ai-cancel'),
        label: 'Cancel',
        onPressed: onCancel,
      );
    }
    if (state.loaded) {
      return AppTextButton(
        key: const ValueKey('ask-ai-unload'),
        label: 'Unload',
        onPressed: onUnload,
      );
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final notice = state.notice;
    final slot = _primary();
    final secondary = _secondary();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizeFade(
          child: notice == null
              ? null
              : Padding(
                  key: const ValueKey('ask-ai-notice-row'),
                  padding: const EdgeInsets.only(bottom: AppSpace.s8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          askAiNoticeText[notice]!,
                          key: const ValueKey('ask-ai-notice'),
                          style: AppText.callout.copyWith(
                            color: AppColors.danger,
                          ),
                        ),
                      ),
                      AppTextButton(
                        key: const ValueKey('ask-ai-retry'),
                        label: 'Retry',
                        emphasized: true,
                        onPressed: state.canInitialize ? onLoad : null,
                      ),
                    ],
                  ),
                ),
        ),
        AnimatedSwitcher(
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
            key: ValueKey(state.working ? 'progress' : 'button'),
            child: slot,
          ),
        ),
        SizedBox(
          height: AppSpace.minTarget,
          child: Center(child: secondary),
        ),
      ],
    );
  }
}

/// A filling pill while downloading, a calm indeterminate one while loading.
class _Progress extends StatefulWidget {
  const _Progress({
    super.key,
    required this.phase,
    required this.percent,
    required this.name,
  });

  final AskAiPhase phase;
  final int percent;
  final String name;

  @override
  State<_Progress> createState() => _ProgressState();
}

class _ProgressState extends State<_Progress>
    with SingleTickerProviderStateMixin {
  late final _fill = AnimationController.unbounded(vsync: this);

  bool get _downloading => widget.phase == AskAiPhase.downloading;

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

  Widget _label(Color color) {
    if (!_downloading) {
      return ThinkingIndicator(label: 'Loading ${widget.name}');
    }
    return Text(
      'Downloading ${widget.percent}%',
      style: AppText.label.copyWith(
        color: color,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final label = _downloading
        ? 'Downloading ${widget.name}, ${widget.percent} percent'
        : 'Loading ${widget.name}';
    return Semantics(
      container: true,
      liveRegion: !_downloading,
      label: label,
      child: ExcludeSemantics(
        child: SizedBox(
          height: AppSpace.s48,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.control),
            child: LayoutBuilder(
              builder: (context, box) => Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(
                    color: AppColors.fill,
                    child: Center(child: _label(AppColors.ink)),
                  ),
                  if (_downloading)
                    AnimatedBuilder(
                      animation: _fill,
                      builder: (context, child) => Align(
                        alignment: Alignment.centerLeft,
                        widthFactor: _fill.value.clamp(0.0, 1.0),
                        child: child,
                      ),
                      child: SizedBox(
                        width: box.maxWidth,
                        height: box.maxHeight,
                        child: ColoredBox(
                          color: AppColors.ink,
                          child: Center(child: _label(AppColors.onDark)),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
