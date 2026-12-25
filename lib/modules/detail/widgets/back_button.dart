import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/router/overlay_navigation.dart';

/// Once the backdrop scrolls away a canvas bar fades in behind the button.
class DetailBackButton extends StatelessWidget {
  const DetailBackButton({super.key, required this.scroll, this.trailing});

  final ScrollController scroll;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final backdrop = MediaQuery.sizeOf(context).width * 9 / 16 + top;
    final barHeight = top + AppSpace.minTarget + 2 * AppSpace.s8;
    return Stack(
      children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: barHeight,
          child: IgnorePointer(
            child: ListenableBuilder(
              listenable: scroll,
              builder: (context, child) {
                final offset = scroll.hasClients ? scroll.offset : 0.0;
                final t =
                    ((offset - (backdrop - barHeight - AppSpace.s32)) /
                            AppSpace.s32)
                        .clamp(0.0, 1.0);
                return Opacity(opacity: t, child: child);
              },
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.canvas,
                  border: Border(
                    bottom: BorderSide(color: AppColors.hairline, width: 0.5),
                  ),
                ),
              ),
            ),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.s8),
            child: Semantics(
              button: true,
              label: 'Back',
              excludeSemantics: true,
              onTap: () => context.goBack(),
              child: GestureDetector(
                key: const ValueKey('detail-back'),
                behavior: HitTestBehavior.opaque,
                onTap: () => context.goBack(),
                child: Container(
                  width: AppSpace.minTarget,
                  height: AppSpace.minTarget,
                  decoration: const BoxDecoration(
                    color: AppColors.backButtonFill,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.arrow_back_ios_new_rounded,
                    size: 18,
                    color: AppColors.ink,
                  ),
                ),
              ),
            ),
          ),
        ),
        if (trailing != null)
          Positioned(
            top: 0,
            right: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(AppSpace.s8),
                child: trailing,
              ),
            ),
          ),
      ],
    );
  }
}
