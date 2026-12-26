import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/design_system/foundations/app_text.dart';
import '../../../shared/titles/models/title_view.dart';
import '../models/reply_parts.dart';
import '../models/title_ref.dart';
import '../view_models/reply_titles.dart';
import 'chat_markdown.dart';
import 'chat_title_tile.dart';
import 'message_bubble.dart';

const _unknownNote = 'Not in your library';

sealed class _Item {
  const _Item();
}

class _Words extends _Item {
  const _Words(this.text);

  final String text;
}

class _Unknown extends _Item {
  const _Unknown(this.line);

  final String line;
}

class _Tile extends _Item {
  const _Tile(this.title, this.reason);

  final TitleView title;
  final String reason;
}

List<ReplyTitle> _unknownTitles(
  List<ReplyPart> parts,
  Map<String, TitleView?> known,
  String kind,
  List<TitleRef> candidates,
) => [
  for (final part in parts)
    if (part is ReplyEntry &&
        !known.containsKey(ReplyTitles.keyOf(part.title, kind, candidates)))
      part.title,
];

List<_Item> _layout(
  List<ReplyPart> parts,
  Map<String, TitleView?> known,
  String kind,
  List<TitleRef> candidates,
) {
  final shown = <(int, String)>{};
  final items = <_Item>[];
  void words(String text) {
    if (items.isNotEmpty && items.last is _Words) {
      items[items.length - 1] = _Words('${(items.last as _Words).text}\n$text');
    } else {
      items.add(_Words(text));
    }
  }

  for (final part in parts) {
    switch (part) {
      case ReplyText():
        words(part.text);
      case ReplyEntry():
        final key = ReplyTitles.keyOf(part.title, kind, candidates);
        if (!known.containsKey(key)) {
          words(part.raw);
        } else if (known[key] case final found?) {
          if (shown.add((found.id, found.type))) {
            items.add(_Tile(found, part.title.reason));
          }
        } else if (part.title.hasMarker && part.title.year != null) {
          items.add(_Unknown(part.raw));
        } else {
          words(part.raw);
        }
    }
  }
  return items;
}

/// A model reply as bubbles of text with catalog tiles between them.
class ReplyBody extends ConsumerStatefulWidget {
  const ReplyBody({
    super.key,
    required this.text,
    required this.kind,
    required this.scope,
    this.candidates = const [],
    this.streaming = false,
  });

  final String text;

  /// 'movie', 'tv' or 'any'; the kind of the turn breaks ties between titles.
  final String kind;

  /// Tells this reply's hero tags from those of other replies.
  final Object scope;

  /// The titles the model was offered; a line naming one maps to it.
  final List<TitleRef> candidates;
  final bool streaming;

  @override
  ConsumerState<ReplyBody> createState() => _ReplyBodyState();
}

class _ReplyBodyState extends ConsumerState<ReplyBody> {
  String? _source;
  bool? _streaming;
  List<ReplyPart> _parts = const [];

  List<ReplyPart> get _split {
    if (_source != widget.text || _streaming != widget.streaming) {
      _source = widget.text;
      _streaming = widget.streaming;
      _parts = splitReply(widget.text, complete: !widget.streaming);
    }
    return _parts;
  }

  void _lookUp(List<ReplyTitle> titles) {
    final notifier = ref.read(replyTitlesProvider.notifier);
    final kind = widget.kind;
    final offered = widget.candidates;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) notifier.resolve(titles, kind, offered);
    });
  }

  @override
  Widget build(BuildContext context) {
    final parts = _split;
    final known = ref.watch(replyTitlesProvider);
    final unknown = _unknownTitles(
      parts,
      known,
      widget.kind,
      widget.candidates,
    );
    if (unknown.isNotEmpty) _lookUp(unknown);

    final items = _layout(parts, known, widget.kind, widget.candidates);
    final children = <Widget>[];
    var run = <_Item>[];
    void flush() {
      if (run.isEmpty) return;
      final last = identical(run.last, items.last);
      children.add(_TextRun(items: run, streaming: widget.streaming && last));
      run = [];
    }

    for (final item in items) {
      if (item is _Tile) {
        flush();
        final found = item.title;
        children.add(
          ChatTitleTile(
            key: ValueKey('tile-${found.type}-${found.id}'),
            title: found,
            reason: item.reason,
            heroTag: ('ask-tile', widget.scope, found.type, found.id),
          ),
        );
      } else {
        run.add(item);
      }
    }
    flush();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
  }
}

class _TextRun extends StatelessWidget {
  const _TextRun({required this.items, required this.streaming});

  final List<_Item> items;
  final bool streaming;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.s4),
      child: MessageBubble(
        fromUser: false,
        child: SelectionArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < items.length; i++)
                switch (items[i]) {
                  _Words(:final text) => ChatMarkdown(
                    text: text,
                    streaming: streaming && i == items.length - 1,
                  ),
                  _Unknown(:final line) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ChatMarkdown(text: line),
                      const Text(_unknownNote, style: AppText.footnote),
                    ],
                  ),
                  _Tile() => const SizedBox.shrink(),
                },
            ],
          ),
        ),
      ),
    );
  }
}
