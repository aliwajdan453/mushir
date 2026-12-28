import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../../router/overlay_navigation.dart';
import '../foundations/app_colors.dart';
import '../foundations/app_space.dart';
import '../foundations/app_springs.dart';
import '../foundations/app_text.dart';
import '../foundations/platform_widget.dart';
import 'app_bar_material.dart';

enum AppSheetSize { content, large }

/// `content` sizes to its child; `large` is a scrollable page-style sheet.
Future<T?> showAppSheet<T>(
  BuildContext context, {
  required ScrollableWidgetBuilder builder,
  AppSheetSize size = AppSheetSize.content,
}) {
  return switch ((context.isCupertino, size)) {
    (true, AppSheetSize.large) => showCupertinoSheet<T>(
      context: context,
      showDragHandle: true,
      scrollableBuilder: builder,
    ),
    (true, AppSheetSize.content) => showCupertinoModalPopup<T>(
      context: context,
      builder: (_) => _SpringSheet(builder: builder),
    ),
    (false, AppSheetSize.large) => _showMaterialSheet<T>(
      context,
      (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.92,
        builder: builder,
      ),
    ),
    (false, AppSheetSize.content) => _showMaterialSheet<T>(
      context,
      (_) => _ScrollHost(builder: builder),
    ),
  };
}

Future<T?> _showMaterialSheet<T>(BuildContext context, WidgetBuilder builder) {
  return showModalBottomSheet<T>(
    context: context,
    backgroundColor: AppColors.surface,
    showDragHandle: true,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: _sheetTop),
    builder: builder,
  );
}

const _sheetTop = BorderRadius.vertical(top: Radius.circular(AppRadius.sheet));

/// Owns the controller content sheets get, and lifts them over the keyboard.
class _ScrollHost extends StatefulWidget {
  const _ScrollHost({required this.builder});

  final ScrollableWidgetBuilder builder;

  @override
  State<_ScrollHost> createState() => _ScrollHostState();
}

class _ScrollHostState extends State<_ScrollHost> {
  final _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SizedBox(
      width: double.infinity,
      child: widget.builder(context, _controller),
    ),
  );
}

// Extra surface under the sheet so the rubber band never shows a gap.
const _surfaceExtension = 160.0;
const _bandDimension = 200.0;
const _bandConstant = 0.55;

class _SpringSheet extends StatefulWidget {
  const _SpringSheet({required this.builder});

  final ScrollableWidgetBuilder builder;

  @override
  State<_SpringSheet> createState() => _SpringSheetState();
}

class _SpringSheetState extends State<_SpringSheet>
    with SingleTickerProviderStateMixin {
  late final _offset = AnimationController.unbounded(vsync: this);
  final _scroll = ScrollController();
  double _raw = 0;

  @override
  void dispose() {
    _offset.dispose();
    _scroll.dispose();
    super.dispose();
  }

  static double _toOffset(double raw) =>
      raw >= 0 ? raw : -AppSprings.rubberBand(-raw, _bandDimension);

  static double _toRaw(double offset) => offset >= 0
      ? offset
      : -(-offset *
            _bandDimension /
            (_bandConstant * (_bandDimension + offset)));

  void _start(DragStartDetails details) {
    _offset.stop();
    _raw = _toRaw(_offset.value);
  }

  void _update(DragUpdateDetails details) {
    _raw += details.primaryDelta ?? 0;
    _offset.value = _toOffset(_raw);
  }

  void _end(DragEndDetails details) => _release(details.primaryVelocity ?? 0);

  void _release(double velocity) {
    final height = context.size?.height ?? 0;
    final projected = _offset.value + AppSprings.projectDistance(velocity);
    if (projected > height / 2) {
      context.dismissOverlay<void>();
      return;
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      _offset.value = 0;
      return;
    }
    _offset.animateWith(
      SpringSimulation(AppSprings.sheet, _offset.value, 0, velocity),
    );
  }

  @override
  Widget build(BuildContext context) {
    final content = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onVerticalDragStart: _start,
      onVerticalDragUpdate: _update,
      onVerticalDragEnd: _end,
      onVerticalDragCancel: () => _release(0),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          const Positioned(
            left: 0,
            right: 0,
            top: 0,
            bottom: -_surfaceExtension,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: _sheetTop,
              ),
            ),
          ),
          Material(
            type: MaterialType.transparency,
            child: SafeArea(
              top: false,
              child: SizedBox(
                width: double.infinity,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const _Grabber(),
                    Flexible(child: widget.builder(context, _scroll)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: AnimatedBuilder(
        animation: _offset,
        child: content,
        builder: (_, child) =>
            Transform.translate(offset: Offset(0, _offset.value), child: child),
      ),
    );
  }
}

class _Grabber extends StatelessWidget {
  const _Grabber();

  @override
  Widget build(BuildContext context) {
    return const ExcludeSemantics(
      child: Padding(
        padding: EdgeInsets.only(top: AppSpace.s8),
        child: SizedBox(
          width: AppSpace.s40,
          height: AppSpace.s4,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.placeholder,
              borderRadius: BorderRadius.all(Radius.circular(AppRadius.pill)),
            ),
          ),
        ),
      ),
    );
  }
}

/// Header plus scrolling slivers for a `large` sheet.
class AppSheetPage extends PlatformWidget {
  const AppSheetPage({
    super.key,
    required this.title,
    required this.controller,
    required this.slivers,
    this.leading,
    this.trailing,
  });

  final String title;
  final Widget? leading;
  final Widget? trailing;
  final ScrollController controller;
  final List<Widget> slivers;

  Widget _page({required bool centered}) {
    return SafeArea(
      top: false,
      child: Column(
        children: [
          _SheetHeader(
            title: title,
            leading: leading,
            trailing: trailing,
            centered: centered,
          ),
          Expanded(
            child: CustomScrollView(controller: controller, slivers: slivers),
          ),
        ],
      ),
    );
  }

  @override
  Widget buildCupertino(BuildContext context) => Material(
    color: AppColors.canvas,
    child: Padding(
      padding: const EdgeInsets.only(top: AppSpace.s12),
      child: _page(centered: true),
    ),
  );

  @override
  Widget buildMaterial(BuildContext context) => _page(centered: false);
}

class _SheetHeader extends StatelessWidget {
  const _SheetHeader({
    required this.title,
    required this.centered,
    required this.leading,
    required this.trailing,
  });

  final String title;
  final Widget? leading;
  final Widget? trailing;
  final bool centered;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: AppSpace.s48,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.page),
        child: NavigationToolbar(
          centerMiddle: centered,
          middleSpacing: AppSpace.s12,
          leading: leading == null
              ? null
              : BarEdge(alignment: Alignment.centerLeft, child: leading!),
          trailing: trailing == null
              ? null
              : BarEdge(alignment: Alignment.centerRight, child: trailing!),
          middle: Semantics(
            header: true,
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.headline,
            ),
          ),
        ),
      ),
    );
  }
}
