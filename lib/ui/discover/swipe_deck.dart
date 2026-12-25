import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:movies_app/data/title_view.dart';
import 'package:movies_app/ui/common/poster_image.dart';
import 'package:movies_app/ui/discover/deck_card.dart';
import 'package:movies_app/ui/discover/deck_physics.dart';
import 'package:movies_app/ui/discover/round_action.dart';
import 'package:movies_app/ui/theme.dart';

typedef TitleAction = Future<void> Function(TitleView title);

class SwipeDeck extends StatefulWidget {
  const SwipeDeck({
    super.key,
    required this.titles,
    required this.onWatched,
    required this.onNotInterested,
    required this.onRate,
    required this.onOpen,
  });

  final List<TitleView> titles;
  final TitleAction onWatched;
  final TitleAction onNotInterested;
  final ValueChanged<TitleView> onRate;
  final ValueChanged<TitleView> onOpen;

  @override
  State<SwipeDeck> createState() => _SwipeDeckState();
}

class _SwipeDeckState extends State<SwipeDeck> with TickerProviderStateMixin {
  late final AnimationController _x;
  late final AnimationController _y;
  double _dx = 0;
  double _dy = 0;
  bool _committing = false;
  Offset _origin = Offset.zero;
  Offset _grab = Offset.zero;
  double _cardWidth = 280;
  final List<DragSample> _samples = [];

  TitleView? get _top => widget.titles.isEmpty ? null : widget.titles.first;

  static String _keyOf(TitleView t) => '${t.type}-${t.id}';

  @override
  void initState() {
    super.initState();
    _x = AnimationController.unbounded(vsync: this)
      ..addListener(() => setState(() => _dx = _x.value));
    _y = AnimationController.unbounded(vsync: this)
      ..addListener(() => setState(() => _dy = _y.value));
    WidgetsBinding.instance.addPostFrameCallback((_) => _preload());
  }

  @override
  void didUpdateWidget(covariant SwipeDeck oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldKey = oldWidget.titles.isEmpty
        ? null
        : _keyOf(oldWidget.titles.first);
    final newTop = _top;
    if (oldKey != (newTop == null ? null : _keyOf(newTop))) {
      _x.stop();
      _y.stop();
      _dx = 0;
      _dy = 0;
      _committing = false;
      _preload();
    }
  }

  @override
  void dispose() {
    _x.dispose();
    _y.dispose();
    super.dispose();
  }

  /// Warm the next three posters so the following cards never pop in.
  void _preload() {
    if (!mounted) return;
    for (final t in widget.titles.skip(1).take(3)) {
      precachePoster(context, t.posterPath, _cardWidth);
    }
  }

  void _onStart(DragStartDetails details) {
    if (_top == null || _committing) return;
    _x.stop();
    _y.stop();
    _origin = details.localPosition;
    _grab = Offset(_dx, _dy);
    _samples
      ..clear()
      ..add(DragSample(details.localPosition, details.sourceTimeStamp));
  }

  void _onUpdate(DragUpdateDetails details) {
    if (_top == null || _committing) return;
    final delta = details.localPosition - _origin;
    _samples.add(DragSample(details.localPosition, details.sourceTimeStamp));
    if (_samples.length > 8) _samples.removeAt(0);
    setState(() {
      _dx = _grab.dx + delta.dx;
      _dy = _grab.dy + delta.dy * 0.42;
    });
  }

  void _onEnd(DragEndDetails details) {
    if (_top == null || _committing) return;
    final velocity = releaseVelocity(_samples, details);
    final projected = _dx + projectDistance(velocity.dx);
    final width = MediaQuery.sizeOf(context).width;
    final threshold = width * 0.26;
    if (projected > threshold || _dx > width * 0.34) {
      _commit(1, velocity);
    } else if (projected < -threshold || _dx < -width * 0.34) {
      _commit(-1, velocity);
    } else {
      _settle(velocity);
    }
  }

  void _onCancel() {
    if (_committing) return;
    _settle(Offset.zero);
  }

  Future<void> _commit(int direction, Offset velocity) async {
    final title = _top;
    if (title == null) return;
    _committing = true;
    unawaited(HapticFeedback.mediumImpact());
    final width = MediaQuery.sizeOf(context).width;
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (!reduce) {
      final exitX = direction * width * 1.45;
      final exitY = (_dy + velocity.dy * 0.12).clamp(-120.0, 120.0);
      final flick = velocity.dx.abs() > 500;
      await Future.wait([
        _spring(_x, _dx, exitX, velocity.dx, bounce: flick, response: 0.28),
        _spring(
          _y,
          _dy,
          exitY,
          velocity.dy * 0.4,
          bounce: false,
          response: 0.28,
        ),
      ]);
    }
    if (!mounted) return;
    await _finish(direction, title);
  }

  Future<void> _settle(Offset velocity) {
    return Future.wait([
      _spring(_x, _dx, 0, velocity.dx, bounce: false, response: 0.34),
      _spring(_y, _dy, 0, velocity.dy * 0.42, bounce: false, response: 0.34),
    ]);
  }

  /// Saves the mark. The deck drops the card itself once the mark lands; if
  /// saving failed the same card is still on top, so bring it back.
  Future<void> _finish(int direction, TitleView title) async {
    try {
      await (direction > 0
          ? widget.onWatched(title)
          : widget.onNotInterested(title));
    } catch (_) {
      // The caller already told the user; fall through and restore the card.
    } finally {
      final top = _top;
      if (mounted && top != null && _keyOf(top) == _keyOf(title)) {
        _committing = false;
        unawaited(_settle(Offset.zero));
      }
    }
  }

  Future<void> _spring(
    AnimationController controller,
    double from,
    double target,
    double velocity, {
    required bool bounce,
    required double response,
  }) {
    final simulation = SpringSimulation(
      springDescription(bounce: bounce, response: response),
      from,
      target,
      velocity,
    );
    return controller.animateWith(simulation);
  }

  void _pressWatched() {
    if (_top == null || _committing) return;
    _commit(1, const Offset(1100, -80));
  }

  void _pressNotInterested() {
    if (_top == null || _committing) return;
    _commit(-1, const Offset(-1100, -80));
  }

  @override
  Widget build(BuildContext context) {
    final top = _top;
    if (top == null) return const SizedBox.shrink();
    final next = widget.titles.length > 1 ? widget.titles[1] : null;
    final width = MediaQuery.sizeOf(context).width;
    final travel = (_dx.abs() / (width * 0.42)).clamp(0.0, 1.0);
    final progress = (_dx / 120).clamp(-1.0, 1.0);
    final lift = 0.94 + 0.06 * travel;

    return Column(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) {
              final maxW = box.maxWidth - 2 * AppSpace.page;
              final maxH = box.maxHeight - 2 * AppSpace.s8;
              final cardW = math.min(maxW, maxH * 2 / 3);
              _cardWidth = cardW;
              return Center(
                child: SizedBox(
                  width: cardW,
                  height: cardW * 3 / 2,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      if (next != null)
                        Positioned.fill(
                          child: Transform.translate(
                            offset: Offset(0, 10 * (1 - travel)),
                            child: Transform.scale(
                              scale: lift,
                              child: Opacity(
                                opacity: 0.55 + 0.45 * travel,
                                child: DeckCard(
                                  key: ValueKey('deck-${_keyOf(next)}'),
                                  title: next,
                                  width: cardW,
                                ),
                              ),
                            ),
                          ),
                        ),
                      Positioned.fill(
                        child: Semantics(
                          label:
                              '${top.title}. Swipe right if watched, '
                              'left if not interested. Double tap for details.',
                          onTap: () => widget.onOpen(top),
                          child: GestureDetector(
                            key: ValueKey('deck-top-${_keyOf(top)}'),
                            onTap: () => widget.onOpen(top),
                            onPanStart: _onStart,
                            onPanUpdate: _onUpdate,
                            onPanEnd: _onEnd,
                            onPanCancel: _onCancel,
                            child: Opacity(
                              opacity: (1 - 0.2 * travel).clamp(0.75, 1),
                              child: Transform.translate(
                                offset: Offset(_dx, _dy),
                                child: Transform.rotate(
                                  angle: (_dx / 220).clamp(-0.22, 0.22),
                                  alignment: Alignment.bottomCenter,
                                  child: DeckCard(
                                    title: top,
                                    width: cardW,
                                    stamp: progress,
                                    heroTag: 'discover-${_keyOf(top)}',
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.s24,
            AppSpace.s8,
            AppSpace.s24,
            AppSpace.s12,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: RoundAction(
                  key: const ValueKey('deck-pass'),
                  icon: Icons.close_rounded,
                  label: 'Not interested',
                  onPressed: _pressNotInterested,
                ),
              ),
              Expanded(
                child: RoundAction(
                  key: const ValueKey('deck-rate'),
                  icon: Icons.star_rounded,
                  label: 'Rate',
                  filled: true,
                  onPressed: () => widget.onRate(top),
                ),
              ),
              Expanded(
                child: RoundAction(
                  key: const ValueKey('deck-watched'),
                  icon: Icons.check_rounded,
                  label: 'Watched',
                  onPressed: _pressWatched,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
