import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/app_bottom_bar.dart';
import '../../../core/design_system/components/primary_button.dart';
import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_motion.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/design_system/foundations/app_springs.dart';
import '../../../core/design_system/foundations/app_text.dart';
import '../../../shared/titles/models/title_format.dart';
import '../../../shared/titles/models/title_view.dart';
import '../../../shared/titles/widgets/poster_image.dart';

const minimumPicks = 3;

class SelectionBar extends StatelessWidget {
  const SelectionBar({
    super.key,
    required this.count,
    required this.recent,
    required this.saving,
    required this.onContinue,
  });

  final int count;
  final List<TitleView> recent;
  final bool saving;
  final VoidCallback onContinue;

  String get _headline => count == 0
      ? 'Nothing selected yet'
      : count == 1
      ? '1 selected'
      : '$count selected';

  String get _sub => count < minimumPicks
      ? 'Pick ${minimumPicks - count} more to continue'
      : 'Ready when you are';

  @override
  Widget build(BuildContext context) {
    return AppBottomBar(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.page,
          AppSpace.s12,
          AppSpace.page,
          AppSpace.s12,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                _PosterStack(recent: recent),
                Expanded(
                  child: Semantics(
                    liveRegion: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _SwapText(text: _headline, style: AppText.label),
                        _SwapText(text: _sub, style: AppText.footnote),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.s12),
            SizedBox(
              width: double.infinity,
              child: PrimaryButton(
                key: const ValueKey('onboarding-continue'),
                label: saving ? 'Saving' : 'Continue',
                onPressed: count >= minimumPicks && !saving ? onContinue : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SwapText extends StatelessWidget {
  const _SwapText({required this.text, required this.style});

  final String text;
  final TextStyle style;

  static Widget _layout(Widget? current, List<Widget> previous) =>
      Stack(alignment: Alignment.centerLeft, children: [...previous, ?current]);

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: AppMotion.of(context, AppMotion.quick),
    layoutBuilder: _layout,
    child: Text(text, key: ValueKey(text), style: style),
  );
}

class _PosterStack extends StatefulWidget {
  const _PosterStack({required this.recent});

  final List<TitleView> recent;

  static const width = 32.0;
  static const height = 48.0;
  static const step = 20.0;

  @override
  State<_PosterStack> createState() => _PosterStackState();
}

class _PosterStackState extends State<_PosterStack> {
  // Posters that left the stack, kept until their exit animation ends.
  final Map<String, ({TitleView title, double left})> _leaving = {};
  List<TitleView> _previous = const [];

  static String _id(TitleView t) => '${t.type}-${t.id}';

  double _left(int index, int length) =>
      _PosterStack.step * (length - 1 - index);

  @override
  void initState() {
    super.initState();
    _previous = widget.recent;
  }

  @override
  void didUpdateWidget(_PosterStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    final now = {for (final t in widget.recent) _id(t)};
    for (var i = 0; i < _previous.length; i++) {
      final gone = _previous[i];
      if (!now.contains(_id(gone))) {
        _leaving[_id(gone)] = (title: gone, left: _left(i, _previous.length));
      }
    }
    for (final t in widget.recent) {
      _leaving.remove(_id(t));
    }
    _previous = widget.recent;
  }

  void _removed(String id) {
    if (mounted) setState(() => _leaving.remove(id));
  }

  @override
  Widget build(BuildContext context) {
    final recent = widget.recent;
    if (recent.isEmpty && _leaving.isEmpty) return const SizedBox.shrink();
    final shown = recent.isEmpty ? 1 : recent.length;
    final width = _PosterStack.width + _PosterStack.step * (shown - 1);
    return Padding(
      padding: const EdgeInsets.only(right: AppSpace.s12),
      child: SizedBox(
        width: width,
        height: _PosterStack.height,
        child: ExcludeSemantics(
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              for (final entry in _leaving.entries)
                _StackPoster(
                  key: ValueKey('stack-${entry.key}'),
                  title: entry.value.title,
                  left: entry.value.left,
                  visible: false,
                  onGone: () => _removed(entry.key),
                ),
              // Oldest of the shown picks at the back, newest on top.
              for (var i = recent.length - 1; i >= 0; i--)
                _StackPoster(
                  key: ValueKey('stack-${_id(recent[i])}'),
                  title: recent[i],
                  left: _left(i, recent.length),
                  visible: true,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StackPoster extends StatelessWidget {
  const _StackPoster({
    super.key,
    required this.title,
    required this.left,
    required this.visible,
    this.onGone,
  });

  final TitleView title;
  final double left;
  final bool visible;
  final VoidCallback? onGone;

  @override
  Widget build(BuildContext context) => AnimatedPositioned(
    duration: AppMotion.of(context, AppMotion.medium),
    curve: AppMotion.curve,
    left: left,
    child: _PopIn(
      visible: visible,
      onGone: onGone,
      child: Container(
        key: ValueKey('bar-${title.type}-${title.id}'),
        width: _PosterStack.width,
        height: _PosterStack.height,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: AppColors.surface, width: 2),
        ),
        child: PosterImage(
          path: title.posterPath,
          title: title.title,
          size: PosterSize.w185,
          cacheWidth: _PosterStack.width,
          radius: 4,
        ),
      ),
    ),
  );
}

/// Scale and fade driven by a spring; calls [onGone] once hidden.
class _PopIn extends StatefulWidget {
  const _PopIn({required this.visible, required this.child, this.onGone});

  final bool visible;
  final VoidCallback? onGone;
  final Widget child;

  @override
  State<_PopIn> createState() => _PopInState();
}

class _PopInState extends State<_PopIn> with SingleTickerProviderStateMixin {
  late final AnimationController _progress = AnimationController.unbounded(
    value: 0,
    vsync: this,
  );
  late final Animation<double> _scale = _progress.drive(
    Tween<double>(begin: 0.6, end: 1),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_progress.isAnimating && _progress.value == 0 && widget.visible) {
      _run();
    }
  }

  @override
  void didUpdateWidget(_PopIn oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.visible != widget.visible) _run();
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  void _run() {
    final target = widget.visible ? 1.0 : 0.0;
    if (MediaQuery.disableAnimationsOf(context)) {
      _progress.value = target;
      if (!widget.visible) _finish();
      return;
    }
    _progress
        .animateWith(
          SpringSimulation(
            AppSprings.settle,
            _progress.value,
            target,
            _progress.velocity,
          ),
        )
        .whenComplete(_finish);
  }

  void _finish() {
    if (!widget.visible && mounted) widget.onGone?.call();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _progress,
    child: ScaleTransition(scale: _scale, child: widget.child),
  );
}
