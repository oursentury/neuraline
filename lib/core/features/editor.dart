import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:neuraline/core/models/objectbox/repositories/note_repository.dart';
import 'package:neuraline/theming/colors.dart';
import 'package:appflowy_editor/appflowy_editor.dart';

class NeuralineNoteEditor extends StatefulWidget {
  final int noteId;
  final String initialContent; // Expects JSON string or empty

  const NeuralineNoteEditor({
    super.key,
    required this.initialContent,
    required this.noteId,
  });

  @override
  State<NeuralineNoteEditor> createState() => _NeuralineNoteEditorState();
}

class _NeuralineNoteEditorState extends State<NeuralineNoteEditor> {
  late final EditorState _editorState;
  StreamSubscription? _editorSubscription;
  Timer? _autosaveTimer;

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
        final json = jsonDecode(widget.initialContent);
        _editorState = EditorState(document: Document.fromJson(json));
      } catch (e) {
        // Fallback if the initialContent isn't valid JSON
        _editorState = EditorState.blank(withInitialText: true);
      }
    }

    _editorSubscription = _editorState.transactionStream.listen((transaction) {
      _triggerAutosave();
    });
  }

  void _triggerAutosave() {
    if (widget.noteId <= 0) return;

    _autosaveTimer?.cancel();
    _autosaveTimer = Timer(const Duration(seconds: 2), () {
      final jsonContent = jsonEncode(_editorState.document.toJson());
      context.read<NoteRepository>().updateNoteContent(
        widget.noteId,
        jsonContent,
      );
    });
  }

  @override
  void dispose() {
    _autosaveTimer?.cancel();
    _editorSubscription?.cancel();
    _editorState.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppFlowyEditor(
      editorState: _editorState,
      editable: true,
      characterShortcutEvents: [
        ...standardCharacterShortcutEvents,
        buildNeuralineMacroEngine(),
      ],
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
