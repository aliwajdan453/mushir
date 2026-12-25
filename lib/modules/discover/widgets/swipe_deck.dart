import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_icons.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/design_system/foundations/app_springs.dart';
import '../../../shared/titles/models/title_view.dart';
import '../../../shared/titles/widgets/poster_image.dart';
import 'deck_card.dart';
import 'deck_physics.dart';
import 'round_action.dart';

typedef TitleAction = Future<void> Function(TitleView title);

class SwipeDeck extends StatefulWidget {
  const SwipeDeck({
    super.key,
    required this.titles,
    required this.onWatched,
    required this.onNotInterested,
    required this.onWatchlist,
    required this.onRate,
    required this.onOpen,
  });

  final List<TitleView> titles;
  final TitleAction onWatched;
  final TitleAction onNotInterested;
  final TitleAction onWatchlist;
  final ValueChanged<TitleView> onRate;
  final ValueChanged<TitleView> onOpen;

  @override
  State<SwipeDeck> createState() => _SwipeDeckState();
}

class _SwipeDeckState extends State<SwipeDeck> with TickerProviderStateMixin {
  late final AnimationController _x;
  late final AnimationController _y;
  late final Listenable _motion;
  late final Animation<double> _watchedStamp;
  late final Animation<double> _passStamp;
  bool _committing = false;
  Offset _origin = Offset.zero;
  Offset _grab = Offset.zero;
  double _cardWidth = 280;
  final List<DragSample> _samples = [];
  // Cards are built once per title and width; keys keep the poster alive when
  // the next card becomes the top one.
  final Map<String, DeckCard> _cards = {};
  final Map<String, GlobalKey> _keys = {};

  double get _dx => _x.value;
  double get _dy => _y.value;

  TitleView? get _top => widget.titles.isEmpty ? null : widget.titles.first;

  static String _keyOf(TitleView t) => '${t.type}-${t.id}';

  @override
  void initState() {
    super.initState();
    _x = AnimationController.unbounded(vsync: this);
    _y = AnimationController.unbounded(vsync: this);
    _motion = Listenable.merge([_x, _y]);
    _watchedStamp = _x.drive(const _StampFade(1));
    _passStamp = _x.drive(const _StampFade(-1));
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
      _x
        ..stop()
        ..value = 0;
      _y
        ..stop()
        ..value = 0;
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
    _x.value = _grab.dx + delta.dx;
    _y.value = _grab.dy + delta.dy * 0.42;
  }

  void _onEnd(DragEndDetails details) {
    if (_top == null || _committing) return;
    final velocity = releaseVelocity(_samples, details);
    final projected = _dx + AppSprings.projectDistance(velocity.dx);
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

  Future<void> _commit(int direction, Offset velocity) {
    return _leave(
      () => _exitSide(direction, velocity),
      direction > 0 ? widget.onWatched : widget.onNotInterested,
    );
  }

  Future<void> _commitUp() => _leave(_exitUp, widget.onWatchlist);

  Future<void> _exitSide(int direction, Offset velocity) {
    final width = MediaQuery.sizeOf(context).width;
    final exitX = direction * width * 1.45;
    final exitY = (_dy + velocity.dy * 0.12).clamp(-120.0, 120.0);
    final flick = velocity.dx.abs() > 500;
    return Future.wait([
      _spring(_x, _dx, exitX, velocity.dx, bounce: flick, response: 0.28),
      _spring(_y, _dy, exitY, velocity.dy * 0.4, bounce: false, response: 0.28),
    ]);
  }

  Future<void> _exitUp() {
    final height = MediaQuery.sizeOf(context).height;
    return Future.wait([
      _spring(_x, _dx, 0, 0, bounce: false, response: 0.28),
      _spring(_y, _dy, -height * 1.2, -1100, bounce: false, response: 0.28),
    ]);
  }

  Future<void> _leave(Future<void> Function() exit, TitleAction action) async {
    final title = _top;
    if (title == null) return;
    _committing = true;
    unawaited(HapticFeedback.mediumImpact());
    if (!MediaQuery.disableAnimationsOf(context)) await exit();
    if (!mounted) return;
    await _finish(action, title);
  }

  Future<void> _settle(Offset velocity) {
    return Future.wait([
      _spring(_x, _dx, 0, velocity.dx, bounce: false, response: 0.34),
      _spring(_y, _dy, 0, velocity.dy * 0.42, bounce: false, response: 0.34),
    ]);
  }

  /// The deck drops the card on success; after a failure bring it back.
  Future<void> _finish(TitleAction action, TitleView title) async {
    try {
      await action(title);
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
      AppSprings.spring(response: response, damping: bounce ? 0.82 : 1),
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

  void _pressWatchlist() {
    if (_top == null || _committing) return;
    _commitUp();
  }

  DeckCard _cardFor(TitleView title, double width) {
    final key = _keyOf(title);
    final cached = _cards[key];
    if (cached != null &&
        cached.width == width &&
        identical(cached.title, title)) {
      return cached;
    }
    return _cards[key] = DeckCard(
      key: _keys.putIfAbsent(key, GlobalKey.new),
      title: title,
      width: width,
      heroTag: 'discover-$key',
    );
  }

  void _forgetOthers(Set<String> keep) {
    _cards.removeWhere((key, _) => !keep.contains(key));
    _keys.removeWhere((key, _) => !keep.contains(key));
  }

  Widget _layoutDeck(BuildContext context, BoxConstraints box) {
    final top = _top;
    if (top == null) return const SizedBox.shrink();
    final next = widget.titles.length > 1 ? widget.titles[1] : null;
    final maxW = box.maxWidth - 2 * AppSpace.page;
    final maxH = box.maxHeight - 2 * AppSpace.s8;
    final cardW = math.min(maxW, maxH * 2 / 3);
    _cardWidth = cardW;
    final topCard = _cardFor(top, cardW);
    final nextCard = next == null ? null : _cardFor(next, cardW);
    _forgetOthers({_keyOf(top), ?(next == null ? null : _keyOf(next))});
    final screen = MediaQuery.sizeOf(context);
    return Center(
      child: SizedBox(
        width: cardW,
        height: cardW * 3 / 2,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            if (nextCard != null)
              Positioned.fill(
                key: const ValueKey('deck-slot-next'),
                child: _NextCard(
                  motion: _motion,
                  x: _x,
                  y: _y,
                  screen: screen,
                  child: nextCard,
                ),
              ),
            Positioned.fill(
              key: const ValueKey('deck-slot-top'),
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
                  child: _TopCard(
                    motion: _motion,
                    x: _x,
                    y: _y,
                    watchedStamp: _watchedStamp,
                    passStamp: _passStamp,
                    child: topCard,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _rateTop() {
    final top = _top;
    if (top != null) widget.onRate(top);
  }

  @override
  Widget build(BuildContext context) {
    if (_top == null) return const SizedBox.shrink();
    return Column(
      children: [
        Expanded(child: LayoutBuilder(builder: _layoutDeck)),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.s12,
            AppSpace.s8,
            AppSpace.s12,
            AppSpace.s12,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: RoundAction(
                  key: const ValueKey('deck-pass'),
                  icon: AppIcons.close,
                  label: 'Not interested',
                  onPressed: _pressNotInterested,
                ),
              ),
              Expanded(
                child: RoundAction(
                  key: const ValueKey('deck-watchlist'),
                  icon: AppIcons.watchlist,
                  label: 'Watchlist',
                  onPressed: _pressWatchlist,
                ),
              ),
              Expanded(
                child: RoundAction(
                  key: const ValueKey('deck-rate'),
                  icon: AppIcons.star,
                  label: 'Rate',
                  filled: true,
                  onPressed: _rateTop,
                ),
              ),
              Expanded(
                child: RoundAction(
                  key: const ValueKey('deck-watched'),
                  icon: AppIcons.check,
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

/// Stamp opacity from the horizontal offset: [sign] picks the swipe side.
class _StampFade extends Animatable<double> {
  const _StampFade(this.sign);

  final int sign;

  @override
  double transform(double t) {
    final progress = (sign * t / 120).clamp(0.0, 1.0);
    return progress > 0.15 ? progress : 0;
  }
}

class _TopCard extends StatelessWidget {
  const _TopCard({
    required this.motion,
    required this.x,
    required this.y,
    required this.watchedStamp,
    required this.passStamp,
    required this.child,
  });

  final Listenable motion;
  final Animation<double> x;
  final Animation<double> y;
  final Animation<double> watchedStamp;
  final Animation<double> passStamp;
  final Widget child;

  Widget _move(BuildContext context, Widget? card) {
    return Transform.translate(
      offset: Offset(x.value, y.value),
      child: Transform.rotate(
        angle: (x.value / 220).clamp(-0.22, 0.22),
        alignment: Alignment.bottomCenter,
        child: card,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: motion,
      builder: _move,
      child: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(child: child),
          Positioned(
            top: AppSpace.s20,
            left: AppSpace.s20,
            child: DeckStamp(label: 'WATCHED', opacity: watchedStamp),
          ),
          Positioned(
            top: AppSpace.s20,
            right: AppSpace.s20,
            child: DeckStamp(label: 'PASS', opacity: passStamp),
          ),
        ],
      ),
    );
  }
}

/// Next-card progress 0..1 from the larger of sideways and upward travel.
double _deckTravel(double x, double y, Size screen) {
  final side = x.abs() / (screen.width * 0.42);
  final up = -y / (screen.height * 0.42);
  return math.max(side, up).clamp(0.0, 1.0);
}

class _NextCard extends StatelessWidget {
  const _NextCard({
    required this.motion,
    required this.x,
    required this.y,
    required this.screen,
    required this.child,
  });

  final Listenable motion;
  final Animation<double> x;
  final Animation<double> y;
  final Size screen;
  final Widget child;

  Widget _lift(BuildContext context, Widget? card) {
    final travel = _deckTravel(x.value, y.value, screen);
    return Transform.translate(
      offset: Offset(0, 10 * (1 - travel)),
      child: Transform.scale(scale: 0.94 + 0.06 * travel, child: card),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: motion,
      builder: _lift,
      child: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(child: child),
          IgnorePointer(
            child: CustomPaint(
              painter: _DimPainter(motion: motion, x: x, y: y, screen: screen),
            ),
          ),
        ],
      ),
    );
  }
}

/// Canvas-coloured veil over the next card; alpha falls .45 to 0 with travel.
class _DimPainter extends CustomPainter {
  _DimPainter({
    required Listenable motion,
    required this.x,
    required this.y,
    required this.screen,
  }) : super(repaint: motion);

  final Animation<double> x;
  final Animation<double> y;
  final Size screen;

  @override
  void paint(Canvas canvas, Size size) {
    final travel = _deckTravel(x.value, y.value, screen);
    final alpha = 0.45 * (1 - travel);
    if (alpha <= 0) return;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Offset.zero & size,
        const Radius.circular(AppRadius.deck),
      ),
      Paint()..color = AppColors.canvas.withValues(alpha: alpha),
    );
  }

  @override
  bool shouldRepaint(_DimPainter oldDelegate) => oldDelegate.screen != screen;
}
