import 'package:flutter/material.dart';

enum ExplanationKind { heading, paragraph, bullet, numbered, quote, divider }

class ExplanationBlock {
  const ExplanationBlock(this.kind, this.text, {this.marker = ''});
  final ExplanationKind kind;
  final String text;
  final String marker;
}

final _heading = RegExp(r'^#{1,6}\s*(\S.*)$');
final _boldHeading = RegExp(r'^(?:\*\*|__)(.+?)(?:\*\*|__):?$');
final _bullet = RegExp(r'^[-*+]\s+(.+)$');
final _numbered = RegExp(r'^(\d+)[.)]\s+(.+)$');
final _inline = RegExp(r'\*\*([^*\n]+)\*\*|__([^_\n]+)__|\*([^*\n]+)\*|_([^_\n]+)_|`([^`\n]+)`');

/// A deliberately small, local Markdown subset. No HTML or remote rendering.
List<ExplanationBlock> parseExplanation(String source) {
  final blocks = <ExplanationBlock>[];
  final paragraph = <String>[];
  void flush() {
    if (paragraph.isNotEmpty) {
      blocks.add(ExplanationBlock(ExplanationKind.paragraph, paragraph.join('\n')));
      paragraph.clear();
    }
  }
  for (final raw in source.split(RegExp(r'\r?\n'))) {
    final line = raw.trim();
    if (line.isEmpty) { flush(); continue; }
    final heading = _heading.firstMatch(line);
    final boldHeading = _boldHeading.firstMatch(line);
    final bullet = _bullet.firstMatch(line);
    final numbered = _numbered.firstMatch(line);
    if (heading != null || boldHeading != null) {
      flush();
      blocks.add(ExplanationBlock(ExplanationKind.heading, (heading ?? boldHeading)!.group(1)!));
    } else if (RegExp(r'^(?:-{3,}|\*{3,}|_{3,})$').hasMatch(line)) {
      flush(); blocks.add(const ExplanationBlock(ExplanationKind.divider, ''));
    } else if (bullet != null) {
      flush(); blocks.add(ExplanationBlock(ExplanationKind.bullet, bullet.group(1)!, marker: '•'));
    } else if (numbered != null) {
      flush(); blocks.add(ExplanationBlock(ExplanationKind.numbered, numbered.group(2)!, marker: '${numbered.group(1)}.'));
    } else if (line.startsWith('> ')) {
      flush(); blocks.add(ExplanationBlock(ExplanationKind.quote, line.substring(2)));
    } else {
      paragraph.add(line);
    }
  }
  flush();
  return blocks;
}

String _inlineValue(Match m) => m.group(1) ?? m.group(2) ?? m.group(3) ?? m.group(4) ?? m.group(5)!;

String explanationPlainText(String source) => parseExplanation(source)
    .where((b) => b.kind != ExplanationKind.divider)
    .map((b) => (b.marker.isEmpty ? '' : '${b.marker} ') + b.text.replaceAllMapped(_inline, _inlineValue))
    .join('\n\n');

List<InlineSpan> explanationSpans(String text) {
  final spans = <InlineSpan>[];
  var end = 0;
  for (final m in _inline.allMatches(text)) {
    if (m.start > end) spans.add(TextSpan(text: text.substring(end, m.start)));
    spans.add(TextSpan(text: _inlineValue(m), style: TextStyle(
      fontWeight: m.group(1) != null || m.group(2) != null ? FontWeight.w700 : null,
      fontStyle: m.group(3) != null || m.group(4) != null ? FontStyle.italic : null,
      fontFamily: m.group(5) != null ? 'monospace' : null,
    )));
    end = m.end;
  }
  if (end < text.length) spans.add(TextSpan(text: text.substring(end)));
  return spans;
}

class ExplanationContent extends StatelessWidget {
  const ExplanationContent({super.key, required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final body = theme.textTheme.bodyMedium?.copyWith(fontSize: 15, height: 1.5);
    return SelectionArea(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final block in parseExplanation(text))
        if (block.kind == ExplanationKind.divider)
          const Divider(height: 14)
        else if (block.kind == ExplanationKind.heading)
          Padding(padding: const EdgeInsets.only(top: 9, bottom: 5), child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            Container(width: 3, height: 20, decoration: BoxDecoration(color: colors.primary, borderRadius: BorderRadius.circular(3))),
            const SizedBox(width: 8),
            Expanded(child: Text.rich(TextSpan(children: explanationSpans(block.text)),
              style: theme.textTheme.titleMedium?.copyWith(color: colors.primary, fontWeight: FontWeight.w700))),
          ]))
        else if (block.marker.isNotEmpty)
          Padding(padding: const EdgeInsets.only(bottom: 6), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: const EdgeInsets.only(right: 8), child: Text(block.marker, style: body?.copyWith(color: colors.primary, fontWeight: FontWeight.w600))),
            Expanded(child: Text.rich(TextSpan(children: explanationSpans(block.text)), style: body)),
          ]))
        else if (block.kind == ExplanationKind.quote)
          Container(margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.all(9), decoration: BoxDecoration(color: colors.surfaceContainerHighest, borderRadius: BorderRadius.circular(8)), child: Text.rich(TextSpan(children: explanationSpans(block.text)), style: body?.copyWith(fontStyle: FontStyle.italic)))
        else
          Padding(padding: const EdgeInsets.only(bottom: 8), child: Text.rich(TextSpan(children: explanationSpans(block.text)), style: body)),
    ]));
  }
}
