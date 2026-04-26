import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:highlight/highlight.dart' as hl;

class MarkdownCodeHighlighter extends SyntaxHighlighter {
  @override
  TextSpan format(String source) {
    final res = hl.highlight.parse(source, autoDetection: true);
    return TextSpan(children: _convert(res.nodes!));
  }

  List<InlineSpan> _convert(List<hl.Node> nodes) {
    List<InlineSpan> spans = [];
    for (final node in nodes) {
      if (node.value != null) {
        spans.add(TextSpan(text: node.value, style: _styleFor(node.className)));
      } else if (node.children != null) {
        spans.add(TextSpan(children: _convert(node.children!), style: _styleFor(node.className)));
      }
    }
    return spans;
  }

  TextStyle _styleFor(String? className) {
    switch (className) {
      case 'keyword':
        return const TextStyle(color: Color(0xFFB48DEF));
      case 'built_in':
      case 'function':
        return const TextStyle(color: Color(0xFF6AA6FF));
      case 'string':
        return const TextStyle(color: Color(0xFFFFA657));
      case 'comment':
        return const TextStyle(color: Color(0xFF7C8B93));
      case 'type':
        return const TextStyle(color: Color(0xFF4FD1C5));
      default:
        return const TextStyle(color: Colors.white);
    }
  }
}
