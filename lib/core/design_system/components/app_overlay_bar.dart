import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../router/overlay_navigation.dart';
import '../foundations/app_colors.dart';
import '../foundations/app_icons.dart';
import '../foundations/app_space.dart';
import '../foundations/app_text.dart';
import '../foundations/platform_widget.dart';
import 'app_bar_material.dart';
import 'app_circle_button.dart';

const _fadeDistance = AppSpace.s32;

/// Back button over artwork; a bar and title fade in as the page scrolls.
class AppOverlayBar extends StatefulWidget {
  const AppOverlayBar({
    super.key,
    required this.scroll,
    required this.revealOffset,
    required this.title,
    this.actions = const [],
    this.statusBarFade = false,
  });

  final ScrollController scroll;
  final double revealOffset;
  final String title;

  /// Trailing buttons, each `AppSpace.minTarget` wide.
  final List<Widget> actions;

  /// Dark fade behind the status bar while artwork is under it.
  final bool statusBarFade;

  @override
  State<AppOverlayBar> createState() => _AppOverlayBarState();
}

class _AppOverlayBarState extends State<AppOverlayBar>
    with SingleTickerProviderStateMixin {
  late final _reveal = AnimationController(vsync: this);
  late final _fadeOut = ReverseAnimation(_reveal);
  final _started = ValueNotifier<bool>(false);

  @override
  void initState() {
    super.initState();
    widget.scroll.addListener(_sync);
    _sync();
  }

  @override
  void didUpdateWidget(AppOverlayBar old) {
    super.didUpdateWidget(old);
    if (old.scroll != widget.scroll) {
      old.scroll.removeListener(_sync);
      widget.scroll.addListener(_sync);
    }
    _sync();
  }

  @override
  void dispose() {
    widget.scroll.removeListener(_sync);
    _reveal.dispose();
    _started.dispose();
    super.dispose();
  }

  void _sync() {
    final scroll = widget.scroll;
    final offset = scroll.hasClients ? scroll.offset : 0.0;
    final t = ((offset - widget.revealOffset) / _fadeDistance).clamp(0.0, 1.0);
    _reveal.value = t;
    _started.value = t > 0;
  }

  @override
  Widget build(BuildContext context) {
    final cupertino = context.isCupertino;
    return SizedBox(
      width: double.infinity,
      child: Stack(
        children: [
          if (widget.statusBarFade) _StatusBarFade(opacity: _fadeOut),
          Positioned.fill(
            child: IgnorePointer(
              child: FadeTransition(
                opacity: _reveal,
                child: _BarBackground(started: _started, cupertino: cupertino),
              ),
            ),
          ),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.s8),
              child: SizedBox(
                height: AppSpace.minTarget,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: IgnorePointer(
                        child: FadeTransition(
                          opacity: _reveal,
                          child: _BarTitle(
                            title: widget.title,
                            cupertino: cupertino,
                            actionCount: widget.actions.length,
                          ),
                        ),
                      ),
                    ),
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: _OverlayBackButton(),
                    ),
                    if (widget.actions.isNotEmpty)
                      Align(
                        alignment: Alignment.centerRight,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: AppSpace.s8,
                          children: widget.actions,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusBarFade extends StatelessWidget {
  const _StatusBarFade({required this.opacity});

  final Animation<double> opacity;

  @override
  Widget build(BuildContext context) => Positioned(
    top: 0,
    left: 0,
    right: 0,
    height: MediaQuery.paddingOf(context).top + AppSpace.s32,
    child: IgnorePointer(
      child: FadeTransition(
        opacity: opacity,
        child: const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                AppColors.deckCaptionScrimEnd,
                AppColors.deckCaptionScrimStart,
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _BarBackground extends StatelessWidget {
  const _BarBackground({required this.started, required this.cupertino});

  final ValueListenable<bool> started;
  final bool cupertino;

  @override
  Widget build(BuildContext context) {
    if (!cupertino) return const ColoredBox(color: AppColors.canvas);
    return ValueListenableBuilder<bool>(
      valueListenable: started,
      builder: (context, on, _) => on
          ? const BarHairline(child: BarBlur(child: SizedBox.expand()))
          : const SizedBox.shrink(),
    );
  }
}

final _iosTitle = AppText.headline.copyWith(fontWeight: FontWeight.w600);

class _BarTitle extends StatelessWidget {
  const _BarTitle({
    required this.title,
    required this.cupertino,
    required this.actionCount,
  });

  final String title;
  final bool cupertino;
  final int actionCount;

  static const _slot = AppSpace.minTarget + AppSpace.s8;

  // iOS centres the title on the screen, so both sides reserve the same room.
  EdgeInsets get _insets => cupertino
      ? EdgeInsets.symmetric(horizontal: _slot * math.max(1, actionCount))
      : EdgeInsets.only(left: _slot, right: _slot * actionCount);

  @override
  Widget build(BuildContext context) => Padding(
    padding: _insets,
    child: Align(
      alignment: cupertino ? Alignment.center : Alignment.centerLeft,
      child: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: cupertino ? _iosTitle : AppText.heading,
      ),
    ),
  );
}

class _OverlayBackButton extends StatelessWidget {
  const _OverlayBackButton();

  @override
  Widget build(BuildContext context) => AppCircleButton(
    key: const ValueKey('detail-back'),
    icon: AppIcons.back,
    semanticLabel: 'Back',
    onPressed: context.goBack,
  );
}
