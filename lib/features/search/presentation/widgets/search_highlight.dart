import 'package:flutter/material.dart';

import '../../../../app/theme.dart';
import '../../application/search_text.dart';

/// [text] with the parts matching [query] in bold, in the search
/// highlight color ([SearchColors.highlight]). Accents / diacritics and
/// case are ignored when matching.
class HighlightedText extends StatelessWidget {
  const HighlightedText(
    this.text, {
    super.key,
    required this.query,
    this.style,
    this.maxLines,
  });

  final String text;
  final String query;
  final TextStyle? style;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final base = style ?? DefaultTextStyle.of(context).style;
    final hit = base.copyWith(
      fontWeight: FontWeight.w800,
      color: theme.searchColors.highlight,
    );
    final ranges = highlightRanges(text, query);
    final spans = <TextSpan>[];
    var at = 0;
    for (final (start, end) in ranges) {
      if (start > at) spans.add(TextSpan(text: text.substring(at, start)));
      spans.add(TextSpan(text: text.substring(start, end), style: hit));
      at = end;
    }
    if (at < text.length) spans.add(TextSpan(text: text.substring(at)));
    return Text.rich(
      TextSpan(style: base, children: spans),
      maxLines: maxLines,
      overflow: maxLines == null ? null : TextOverflow.ellipsis,
    );
  }
}
