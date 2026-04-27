import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:neuraline/core/models/objectbox/repositories/note_repository.dart';
import 'package:neuraline/theming/colors.dart';
import 'package:appflowy_editor/appflowy_editor.dart';

class NeuralineNoteEditor extends StatefulWidget {
  final int noteId;
  final String initialContent;
  final Function(int wordCount, int charCount)? onWordCountChanged;
  final Function(String title)? onTitleChanged;

  const NeuralineNoteEditor({
    super.key,
    required this.initialContent,
    required this.noteId,
    this.onWordCountChanged,
    this.onTitleChanged,
  });

  @override
  State<NeuralineNoteEditor> createState() => _NeuralineNoteEditorState();
}

class _NeuralineNoteEditorState extends State<NeuralineNoteEditor> {
  late final EditorState _editorState;
  late final WordCountService _wordCountService;
  StreamSubscription? _editorSubscription;
  Timer? _autosaveTimer;
  Timer? _wordCountTimer;
  int _lastWordCount = 0;
  int _lastCharCount = 0;

  void _emitCurrentWordCounts() {
    final counters = _wordCountService.documentCounters;
    _lastWordCount = counters.wordCount;
    _lastCharCount = counters.charCount;

    // Ensure the callback is executed after the build phase
    if (mounted) {
      Future.microtask(() {
        if (mounted) {
          widget.onWordCountChanged?.call(_lastWordCount, _lastCharCount);
        }
      });
    }
  }

  @override
  void initState() {
    super.initState();

    // Initialize the EditorState
    if (widget.initialContent.isEmpty) {
      // Create a blank document with an initial empty paragraph
      _editorState = EditorState.blank(withInitialText: true);
    } else {
      try {
        // AppFlowy uses JSON for its document structure
        var json = jsonDecode(widget.initialContent) as Map<String, dynamic>;
        // Normalize wrapped format
        if (json.containsKey('document') && json['document'] is Map) {
          json = json['document'] as Map<String, dynamic>;
        }
        _editorState = EditorState(document: Document.fromJson(json));
        debugPrint(
          'Editor: loaded from JSON (${widget.initialContent.length} chars)',
        );
      } catch (e) {
        debugPrint('Editor: JSON parse failed, treating as plain text.');
        final lines = widget.initialContent
            .split('\n')
            .where((l) => l.isNotEmpty)
            .toList();

        _editorState = EditorState(document: Document.fromJson({
          'document': {           // ← wrapper required
            'type': 'page',
            'children': lines.isEmpty
                ? [{'type': 'paragraph', 'children': [], 'attributes': {}, 'data': {'delta': []}}]
                : lines.map((line) => {
                    'type': 'paragraph',
                    'children': [],
                    'attributes': {},
                    'data': {'delta': [{'insert': '$line\n'}]},
                  }).toList(),
          },
        }));
      }
    }

    _editorSubscription = _editorState.transactionStream.listen((transaction) {
      _triggerAutosave();
    });

    _wordCountService = WordCountService(
      editorState: _editorState,
      debounceDuration: const Duration(milliseconds: 300),
    );
    _wordCountService.register();
    _emitCurrentWordCounts();
    _wordCountService.addListener(() {
      final counters = _wordCountService.documentCounters;
      if (counters.wordCount != _lastWordCount ||
          counters.charCount != _lastCharCount) {
        _lastWordCount = counters.wordCount;
        _lastCharCount = counters.charCount;
        widget.onWordCountChanged?.call(_lastWordCount, _lastCharCount);
      }
    });
  }

  void _triggerAutosave() {
    if (widget.noteId <= 0) return;

    _autosaveTimer?.cancel();
    _autosaveTimer = Timer(const Duration(seconds: 2), () {
      final jsonContent = jsonEncode(_editorState.document.toJson());
      debugPrint(
        'Autosave: noteId=${widget.noteId}, json length=${jsonContent.length}',
      );
      context.read<NoteRepository>().updateNoteContent(
        widget.noteId,
        jsonContent,
      );
    });
  }

  @override
  void dispose() {
    _autosaveTimer?.cancel();
    _wordCountTimer?.cancel();
    _editorSubscription?.cancel();
    _wordCountService.dispose();
    _editorState.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(NeuralineNoteEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.noteId == oldWidget.noteId &&
        widget.initialContent != oldWidget.initialContent) {
      _reloadDocumentFromContent(widget.initialContent);
    }
  }

  void _reloadDocumentFromContent(String newContent) {
    try {
      Map<String, dynamic> rootJson;
      try {
        var json = jsonDecode(newContent) as Map<String, dynamic>;
        // Normalize: if it's already wrapped, use as-is
        // If it's a bare page node, wrap it
        if (json.containsKey('document')) {
          rootJson = json;
        } else {
          rootJson = {'document': json};
        }
      } catch (_) {
        // Plain text fallback
        final lines = newContent.split('\n').where((l) => l.isNotEmpty).toList();
        rootJson = {
          'document': {
            'type': 'page',
            'children': lines.map((line) => {
              'type': 'paragraph',
              'children': [],
              'attributes': {},
              'data': {'delta': [{'insert': '$line\n'}]},
            }).toList(),
          },
        };
      }

      final newDoc = Document.fromJson(rootJson);
      final transaction = _editorState.transaction;
      for (final child in _editorState.document.root.children.toList().reversed) {
        transaction.deleteNode(child);
      }
      for (var i = 0; i < newDoc.root.children.length; i++) {
        transaction.insertNode([i], newDoc.root.children[i]);
      }
      _editorState.apply(transaction, withUpdateSelection: false);
    } catch (e) {
      debugPrint('Editor: _reloadDocumentFromContent failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    // Debug: log what content we're rendering
    debugPrint(
      'NeuralineNoteEditor: noteId=${widget.noteId}, content length=${widget.initialContent.length}',
    );
    return AppFlowyEditor(
      editorState: _editorState,
      editable: true,
      characterShortcutEvents: neuralineCharacterShortcutEvents,
      editorStyle: EditorStyle.desktop(
        textStyleConfiguration: TextStyleConfiguration(),
        textSpanDecorator: defaultTextSpanDecoratorForAttribute,
        cursorColor: NeuralineColors.foreground,
        cursorWidth: 2.0,
        selectionColor: Color(0x33FFFFFF),
        padding: EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      ),
    );
  }
}
