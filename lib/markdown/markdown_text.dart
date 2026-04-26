import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:neuraline/markdown/code_syntax_highlighter.dart';

class MarkdownText extends StatelessWidget {
  final String data;
  final MarkdownStyleSheet? styleSheet;
  const MarkdownText({Key? key, required this.data, this.styleSheet}) : super(key: key);
  @override
  Widget build(BuildContext context) {
    return MarkdownBody(
      data: data,
      styleSheet: styleSheet ?? MarkdownStyleSheet.fromTheme(Theme.of(context)).copyWith(
        p: const TextStyle(color: Colors.white, fontSize: 16.0, height: 1.4),
        code: const TextStyle(fontFamily: 'monospace', fontSize: 14.0, color: Colors.orangeAccent),
        h1: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
        h2: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
        // Style thinking process blockquotes
        blockquote: const TextStyle(color: Colors.orange, fontStyle: FontStyle.italic),
        blockquoteDecoration: const BoxDecoration(
          color: Colors.transparent,
          border: Border(left: BorderSide(color: Colors.orange, width: 2)),
        ),
        blockquotePadding: const EdgeInsets.only(left: 16.0, top: 8.0, bottom: 8.0),
      ),
      syntaxHighlighter: MarkdownCodeHighlighter(),
    );
  }
}
