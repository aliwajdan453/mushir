import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/design_system/foundations/app_text.dart';
import '../../../shared/titles/models/title_view.dart';
import '../../../shared/titles/widgets/masonry_delegate.dart';
import '../../../shared/titles/widgets/poster_grid.dart';
import '../models/pick_selection.dart';
import 'pick_tile.dart';

class PickGrid extends StatelessWidget {
  const PickGrid({
    super.key,
    required this.titles,
    required this.selection,
    this.heading,
  });

  final List<TitleView> titles;
  final PickSelection selection;
  final String? heading;

  @override
  Widget build(BuildContext context) {
    final cell = posterDecodeWidth(MediaQuery.sizeOf(context).width);
    final grid = SliverPadding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.page,
        AppSpace.s8,
        AppSpace.page,
        AppSpace.s24,
      ),
      sliver: SliverGrid.builder(
        gridDelegate: const PosterMasonryDelegate(),
        itemCount: titles.length,
        itemBuilder: (context, index) => _PickCell(
          key: ValueKey('cell-${titles[index].type}-${titles[index].id}'),
          title: titles[index],
          selection: selection,
          cacheWidth: cell,
        ),
      ),
    );
    final text = heading;
    if (text == null) return grid;
    return SliverMainAxisGroup(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.page,
            AppSpace.s8,
            AppSpace.page,
            0,
          ),
          sliver: SliverToBoxAdapter(
            child: Semantics(
              header: true,
              child: Text(text, style: AppText.heading),
            ),
          ),
        ),
        grid,
      ],
    );
  }
}

/// Rebuilds its tile only when its own selected flag changes.
class _PickCell extends StatefulWidget {
  const _PickCell({
    super.key,
    required this.title,
    required this.selection,
    required this.cacheWidth,
  });

  final TitleView title;
  final PickSelection selection;
  final double cacheWidth;

  @override
  State<_PickCell> createState() => _PickCellState();
}

class _PickCellState extends State<_PickCell> {
  late bool _selected = _read();

  bool _read() => widget.selection.contains(keyOf(widget.title));

  @override
  void initState() {
    super.initState();
    widget.selection.addListener(_sync);
  }

  @override
  void didUpdateWidget(_PickCell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selection != widget.selection) {
      oldWidget.selection.removeListener(_sync);
      widget.selection.addListener(_sync);
    }
    _selected = _read();
  }

  @override
  void dispose() {
    widget.selection.removeListener(_sync);
    super.dispose();
  }

  void _sync() {
    final next = _read();
    if (next != _selected) setState(() => _selected = next);
  }

  void _toggle() => widget.selection.toggle(widget.title);

  @override
  Widget build(BuildContext context) => PickTile(
    key: ValueKey('pick-${widget.title.type}-${widget.title.id}'),
    title: widget.title,
    cacheWidth: widget.cacheWidth,
    selected: _selected,
    onToggle: _toggle,
  );
}
