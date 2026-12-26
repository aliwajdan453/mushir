import 'package:gpt_markdown/gpt_markdown.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/design_system/foundations/app_text.dart';
import '../models/markdown_text.dart';

/// Model output as styled, selectable text. Nothing in it is fetched or opened.
class ChatMarkdown extends StatefulWidget {
  const ChatMarkdown({super.key, required this.text, this.streaming = false});

  final String text;
  final bool streaming;

  @override
  State<ChatMarkdown> createState() => _ChatMarkdownState();
}

class _ChatMarkdownState extends State<ChatMarkdown> {
  String? _source;
  bool? _streaming;
  Widget? _built;

  @override
  Widget build(BuildContext context) {
    if (_built == null ||
        _source != widget.text ||
        _streaming != widget.streaming) {
      _source = widget.text;
      _streaming = widget.streaming;
      final safe = markdownWithoutImages(widget.text);
      _built = GptMarkdown(
        widget.streaming ? markdownForStreaming(safe) : safe,
        style: AppText.body,
        autolink: false,
        isStreaming: false,
        imageBuilder: (context, url, width, height) => const SizedBox.shrink(),
        inlineLinkBuilder: (link) =>
            TextSpan(children: link.labelSpans, style: link.style),
        inlineSourceTagBuilder: (tag) =>
            TextSpan(text: '[${tag.id}]', style: tag.style),
        inlineLatexBuilder: (tex) =>
            TextSpan(text: tex.source, style: tex.style),
        blockLatexBuilder: (tex) => Text(tex.source, style: AppText.body),
      );
    }
    return SelectionArea(
      child: GptMarkdownTheme(gptThemeData: _theme, child: _built!),
    );
  }
}

const _codeRadius = Radius.circular(AppRadius.control);

final _theme = GptMarkdownThemeData(
  brightness: Brightness.light,
  h1: AppText.headline,
  h2: AppText.headline,
  h3: AppText.label,
  h4: AppText.label,
  h5: AppText.label,
  h6: AppText.label,
  hrLineColor: AppColors.hairline,
  hrLinePadding: const EdgeInsets.symmetric(vertical: AppSpace.s8),
  linkColor: AppColors.ink,
  autoAddDividerLineAfterH1: false,
  inlineCode: const InlineCodeStyle(
    color: AppColors.ink,
    backgroundColor: AppColors.fill,
    borderColor: AppColors.fill,
    borderWidth: 0,
    borderRadius: Radius.circular(AppRadius.poster),
    padding: EdgeInsets.symmetric(horizontal: AppSpace.s4),
  ),
  styleSheet: const GptMarkdownStyleSheet(
    blockSpacing: AppSpace.s8,
    blockQuote: BlockQuoteStyle(
      barColor: AppColors.hairline,
      barWidth: 3,
      barRadius: Radius.circular(AppRadius.pill),
      padding: EdgeInsetsDirectional.only(start: AppSpace.s12),
      textStyle: TextStyle(color: AppColors.textSecondary),
    ),
    list: ListStyle(bulletColor: AppColors.ink, bulletSize: 5),
    codeBlock: CodeBlockStyle(
      backgroundColor: AppColors.fill,
      borderColor: AppColors.fill,
      borderWidth: 0,
      borderRadius: _codeRadius,
      padding: EdgeInsets.all(AppSpace.s12),
      textColor: AppColors.ink,
      showCopyButton: false,
      highlightWhileStreaming: false,
    ),
    table: TableStyle(
      borderColor: AppColors.hairline,
      headerBackground: AppColors.fill,
      cellPadding: EdgeInsets.symmetric(
        horizontal: AppSpace.s8,
        vertical: AppSpace.s4,
      ),
      overflow: TableOverflow.scroll,
    ),
  ),
);
