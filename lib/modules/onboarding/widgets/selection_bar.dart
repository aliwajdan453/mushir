import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/primary_button.dart';
import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/design_system/foundations/app_text.dart';
import '../../../shared/titles/models/title_format.dart';
import '../../../shared/titles/models/title_view.dart';
import '../../../shared/titles/widgets/poster_image.dart';

const minimumPicks = 3;

/// Sticky bottom bar: count, recent posters, Continue.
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

  @override
  Widget build(BuildContext context) {
    final remaining = minimumPicks - count;
    final headline = count == 0
        ? 'Nothing selected yet'
        : count == 1
        ? '1 selected'
        : '$count selected';
    final sub = remaining > 0
        ? 'Pick $remaining more to continue'
        : 'Ready when you are';
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.hairline, width: 0.5)),
      ),
      child: SafeArea(
        top: false,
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
                  _Stack(recent: recent),
                  Expanded(
                    child: Semantics(
                      liveRegion: true,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(headline, style: AppText.label),
                          Text(sub, style: AppText.footnote),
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
                  onPressed: count >= minimumPicks && !saving
                      ? onContinue
                      : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Stack extends StatelessWidget {
  const _Stack({required this.recent});

  final List<TitleView> recent;

  static const _w = 32.0;
  static const _h = 48.0;
  static const _step = 20.0;

  @override
  Widget build(BuildContext context) {
    if (recent.isEmpty) return const SizedBox.shrink();
    final width = _w + _step * (recent.length - 1);
    return Padding(
      padding: const EdgeInsets.only(right: AppSpace.s12),
      child: SizedBox(
        width: width,
        height: _h,
        child: ExcludeSemantics(
          child: Stack(
            children: [
              // Oldest of the shown picks at the back, newest on top.
              for (var i = recent.length - 1; i >= 0; i--)
                Positioned(
                  left: _step * (recent.length - 1 - i),
                  child: Container(
                    key: ValueKey('bar-${recent[i].type}-${recent[i].id}'),
                    width: _w,
                    height: _h,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: AppColors.surface, width: 2),
                    ),
                    child: PosterImage(
                      path: recent[i].posterPath,
                      title: recent[i].title,
                      size: PosterSize.w185,
                      cacheWidth: _w,
                      radius: 4,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
