import 'dart:async';
import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:neuraline/core/models/objectbox/repositories/note_repository.dart';
import 'package:neuraline/widgets/webview.dart';

// ─────────────────────────────────────────────────────────────────────────────
//  STATE
// ─────────────────────────────────────────────────────────────────────────────

sealed class NeuralineState {
  final bool showEditor;
  const NeuralineState({this.showEditor = false});
}

class NeuralineChatMessage {
  final String role;
  final String text;

  const NeuralineChatMessage({
    required this.role,
    required this.text,
  });
}

class NeuralineIsStarting extends NeuralineState {
  const NeuralineIsStarting() : super(showEditor: false);
}

class NeuralineActive extends NeuralineState {
  final bool showChat;
  final bool showWorkflowOverride;
  final int? selectedNodeId;
  final bool isTraversing;
  final int? activeNoteId;
  final String? activeNoteContent;
  final String? activeNoteTitle;
  final int? referenceCount;
  final int? linkCount;
  final String workflowOverride;
  final String coreBehavior;
  final double coreBehaviorIntensity;
  final List<NeuralineChatMessage> chatMessages;

  const NeuralineActive({
    super.showEditor,
    this.showChat = false,
    this.showWorkflowOverride = false,
    this.selectedNodeId,
    this.isTraversing = false,
    this.activeNoteId,
    this.activeNoteContent,
    this.activeNoteTitle,
    this.referenceCount,
    this.linkCount,
    this.workflowOverride = '',
    this.coreBehavior = 'neural_drift',
    this.coreBehaviorIntensity = 1.0,
    this.chatMessages = const [],
  });

  NeuralineActive copyWith({
    bool? showEditor,
    bool? showChat,
    bool? showWorkflowOverride,
    // Use a sentinel to allow explicitly nulling these fields.
    // copyWith(selectedNodeId: null) would be ambiguous otherwise.
    Object? selectedNodeId = _keep,
    bool? isTraversing,
    Object? activeNoteId = _keep,
    Object? activeNoteContent = _keep,
    Object? activeNoteTitle = _keep,
    Object? referenceCount = _keep,
    Object? linkCount = _keep,
    String? workflowOverride,
    String? coreBehavior,
    double? coreBehaviorIntensity,
    List<NeuralineChatMessage>? chatMessages,
  }) {
    return NeuralineActive(
      showEditor:        showEditor        ?? this.showEditor,
      showChat:          showChat          ?? this.showChat,
      showWorkflowOverride:
          showWorkflowOverride ?? this.showWorkflowOverride,
      selectedNodeId:    selectedNodeId    == _keep ? this.selectedNodeId    : selectedNodeId    as int?,
      isTraversing:      isTraversing      ?? this.isTraversing,
      activeNoteId:      activeNoteId      == _keep ? this.activeNoteId      : activeNoteId      as int?,
      activeNoteContent: activeNoteContent == _keep ? this.activeNoteContent : activeNoteContent as String?,
      activeNoteTitle:   activeNoteTitle   == _keep ? this.activeNoteTitle   : activeNoteTitle   as String?,
      referenceCount:    referenceCount    == _keep ? this.referenceCount    : referenceCount    as int?,
      linkCount:         linkCount         == _keep ? this.linkCount         : linkCount         as int?,
      workflowOverride:  workflowOverride  ?? this.workflowOverride,
      coreBehavior:      coreBehavior      ?? this.coreBehavior,
      coreBehaviorIntensity:
          coreBehaviorIntensity ?? this.coreBehaviorIntensity,
      chatMessages:      chatMessages      ?? this.chatMessages,
    );
  }
}

// Sentinel object so copyWith can distinguish "not provided" from "explicitly null".
const Object _keep = Object();

// ─────────────────────────────────────────────────────────────────────────────
//  CUBIT
// ─────────────────────────────────────────────────────────────────────────────

class NeuralineCubit extends Cubit<NeuralineState> {
  final NoteRepository _repository;
  final GlobalKey<NeuralineWebViewState> sphereKey;

  NeuralineCubit(this._repository, this.sphereKey)
      : super(const NeuralineIsStarting());

  // ── Lifecycle ───────────────────────────────────────────────────────────────

  /// Call once from the root widget after BLoC is provided.
  /// Initial nodes are embedded directly into the WebView HTML before first paint.
  void initialize() {
    emit(const NeuralineActive());
    _setCoreBehavior('neural_drift');
  }

  // ── Note selection ──────────────────────────────────────────────────────────

  /// Selects a node by its ObjectBox id: lights it up in the sphere
  /// and loads the note content into the editor.
  void selectNode(int id) {
    final s = _active;
    if (s == null) return;

    final note = _repository.getNote(id);
    if (note == null) {
      debugPrint('selectNode: note $id not found');
      return;
    }

    debugPrint('selectNode: $id "${note.title}" (${note.contentJson.length} chars)');

    // Tell the sphere to keep this node lit while the editor is open.
    _js('window.neuraline.selectNode("$id")');

    emit(s.copyWith(
      showEditor:        true,
      showChat:          false,
      showWorkflowOverride: false,
      selectedNodeId:    id,
      activeNoteId:      note.id,
      activeNoteContent: note.contentJson,
      activeNoteTitle:   note.title,
      referenceCount:    note.referencesOut.length,
      linkCount:         note.referencesIn.length,
    ));
  }

  /// Closes the editor and returns the sphere to its idle state.
  void closeEditor() {
    final s = _active;
    if (s == null) return;
    _js('window.neuraline.clearSelectedNode()');
    emit(s.copyWith(
      showEditor:        false,
      selectedNodeId:    null,
      activeNoteId:      null,
      activeNoteContent: null,
      activeNoteTitle:   null,
    ));
  }

  void openChat({bool openWorkflowOverride = false}) {
    final s = _active;
    if (s == null) return;

    final seededMessages = s.chatMessages.isEmpty
        ? const [
            NeuralineChatMessage(
              role: 'assistant',
              text:
                  'Neuraline Core is awake. Whisper a task, a note idea, or a memory to search.',
            ),
          ]
        : s.chatMessages;

    emit(s.copyWith(
      showEditor: false,
      showChat: true,
      showWorkflowOverride: openWorkflowOverride,
      chatMessages: seededMessages,
    ));
    _setCoreBehavior('neural_drift');
  }

  void closeChat() {
    final s = _active;
    if (s == null) return;
    emit(s.copyWith(
      showChat: false,
      showWorkflowOverride: false,
    ));
    _setCoreBehavior('neural_drift');
  }

  void setWorkflowOverrideVisible(bool visible) {
    final s = _active;
    if (s == null) return;
    emit(s.copyWith(
      showChat: true,
      showEditor: false,
      showWorkflowOverride: visible,
    ));
  }

  void updateWorkflowOverride(String value) {
    final s = _active;
    if (s == null) return;
    emit(s.copyWith(workflowOverride: value));
  }

  Future<void> sendChatMessage(String input) async {
    final s = _active;
    final trimmed = input.trim();
    if (s == null || trimmed.isEmpty) return;

    final withUserMessage = [
      ...s.chatMessages,
      NeuralineChatMessage(role: 'user', text: trimmed),
    ];

    emit(s.copyWith(
      showChat: true,
      showEditor: false,
      chatMessages: withUserMessage,
    ));
    _setCoreBehavior('neural_fire', intensity: 1.15);

    await Future.delayed(const Duration(milliseconds: 350));

    final actionIntent = _inferCoreAction(trimmed);
    if (actionIntent != null) {
      _setCoreBehavior('neural_sync', intensity: 1.2);
    }

    final latest = _active;
    if (latest == null) return;

    final assistantText = _buildCoreReply(
      input: trimmed,
      workflowOverride: latest.workflowOverride,
      actionIntent: actionIntent,
    );

    emit(latest.copyWith(
      showChat: true,
      chatMessages: [
        ...latest.chatMessages,
        NeuralineChatMessage(role: 'assistant', text: assistantText),
      ],
    ));

    await Future.delayed(const Duration(milliseconds: 250));
    _setCoreBehavior('neural_drift');
  }

  // ── Note CRUD ───────────────────────────────────────────────────────────────

  /// Creates a blank note, opens it in the editor, and adds its node
  /// to the sphere immediately.
  void createNewNote({String title = 'Untitled'}) {
    final s = _active;
    if (s == null) return;

    final note = _repository.createNote(title: title, contentJson: '');
    debugPrint('createNewNote: id=${note.id}');

    emit(s.copyWith(
      showEditor:        true,
      showChat:          false,
      showWorkflowOverride: false,
      selectedNodeId:    note.id,
      activeNoteId:      note.id,
      activeNoteContent: note.contentJson,
      activeNoteTitle:   note.title,
      referenceCount:    note.referencesOut.length,
      linkCount:         note.referencesIn.length,
      coreBehavior:      'neural_drift',
      coreBehaviorIntensity: 1.0,
    ));
    _js('window.neuraline.setCoreState("neural_drift", 1.00)');

    _spawnNodeInSphere(note.id);
    _js('window.neuraline.selectNode("${note.id}")');
  }

  void trashNote(int noteId) {
    final trashed = _repository.trashNote(noteId);
    if (!trashed) return;

    _updateNodeInSphere(noteId);

    final s = _active;
    if (s != null && s.activeNoteId == noteId) {
      final note = _repository.getNote(noteId);
      emit(s.copyWith(
        activeNoteTitle: note?.title,
        activeNoteContent: note?.contentJson,
      ));
    }
  }

  void restoreNote(int noteId) {
    final restored = _repository.restoreNote(noteId);
    if (!restored) return;
    _updateNodeInSphere(noteId);
  }

  void deleteNote(int noteId) {
    final impactedNoteIds = _repository.deleteNote(noteId);
    _removeNodeFromSphere(noteId);
    _refreshSphereNodes(impactedNoteIds);

    final s = _active;
    if (s != null && (s.activeNoteId == noteId || s.selectedNodeId == noteId)) {
      _js('window.neuraline.clearSelectedNode()');
      emit(s.copyWith(
        showEditor: false,
        selectedNodeId: null,
        activeNoteId: null,
        activeNoteContent: null,
        activeNoteTitle: null,
        referenceCount: 0,
        linkCount: 0,
      ));
    }
  }

  /// Saves the active note's title and/or content.
  /// Debouncing (e.g. for autosave) should be done at the call site.
  void saveNote({String? title, String? contentJson}) {
    final s = _active;
    if (s == null || s.activeNoteId == null) return;

    final note = _repository.getNote(s.activeNoteId!);
    if (note == null) return;

    if (title != null)       note.title       = title;
    if (contentJson != null) note.contentJson = contentJson;
    note.lastModified = DateTime.now();
    _repository.saveNote(note);

    debugPrint('saveNote: id=${note.id} title="${note.title}" (${note.contentJson.length} chars)');

    emit(s.copyWith(
      activeNoteTitle:   title       ?? s.activeNoteTitle,
      activeNoteContent: contentJson ?? s.activeNoteContent,
    ));

    _updateNodeInSphere(note.id);
  }

  /// Convenience: update only the content (for live autosave from editor).
  void updateActiveNoteContent(String contentJson) {
    final s = _active;
    if (s == null || s.activeNoteId == null) return;
    _repository.updateNoteContent(s.activeNoteId!, contentJson);
    emit(s.copyWith(activeNoteContent: contentJson));
  }

  // ── LLM / AI traversal ─────────────────────────────────────────────────────

  /// Runs the "Neural Path" AI search:
  /// heats up the traversed nodes, then settles on the best match.
  Future<void> aiSearchTraverse(String userQuery) async {
    final s = _active;
    if (s == null || s.isTraversing) return;

    _setCoreBehavior('traversing', intensity: 1.1);
    emit(s.copyWith(
      isTraversing: true,
      coreBehavior: 'traversing',
      coreBehaviorIntensity: 1.1,
    ));

    // TODO: replace with real findSimilarNotes() call
    final neuralPath = <int>[10, 42, 7];
    _js('window.neuraline.setTraversed(${jsonEncode(neuralPath)})');

    await Future.delayed(const Duration(seconds: 4));

    _setCoreBehavior('neural_drift');
    _js('window.neuraline.focusNode("${neuralPath.last}")');
    _js('window.neuraline.setTraversed([])');

    // Re-read state in case it changed during the await.
    final current = _active;
    if (current == null) return;

    emit(current.copyWith(
      isTraversing:   false,
      selectedNodeId: neuralPath.last,
      showEditor:     true,
      coreBehavior:   'neural_drift',
      coreBehaviorIntensity: 1.0,
    ));
  }

  // ── Sphere controls (called from Flutter UI buttons) ────────────────────────

  void setFlattened(bool v)    => _js('window.neuraline.setFlattened($v)');
  void setAutoRotate(bool v)   => _js('window.neuraline.setAutoRotate($v)');
  void setDim(bool v)          => _js('window.neuraline.setDim($v)');

  // ── Private helpers ─────────────────────────────────────────────────────────

  NeuralineActive? get _active =>
      state is NeuralineActive ? state as NeuralineActive : null;

  Map<String, dynamic>? _nodeDataFor(int noteId) {
    final noteIdString = noteId.toString();
    for (final data in _repository.getUniverseData()) {
      if (data['id'] == noteIdString) return data;
    }
    return null;
  }

  void _spawnNodeInSphere(int noteId) {
    final nodeData = _nodeDataFor(noteId);
    if (nodeData == null) {
      debugPrint('_spawnNodeInSphere: node data not found for $noteId');
      return;
    }
    _js('window.neuraline.spawnNode(${jsonEncode(nodeData)})');
  }

  void _updateNodeInSphere(int noteId) {
    final nodeData = _nodeDataFor(noteId);
    if (nodeData == null) {
      debugPrint('_updateNodeInSphere: node data not found for $noteId');
      return;
    }
    sphereKey.currentState?.updateNode(nodeData);
  }

  void _removeNodeFromSphere(int noteId) {
    sphereKey.currentState?.removeNode(noteId);
  }

  void _refreshSphereNodes(Iterable<int> noteIds) {
    for (final noteId in noteIds) {
      _updateNodeInSphere(noteId);
    }
  }

  void _setCoreBehavior(String behavior, {double intensity = 1.0}) {
    final s = _active;
    if (s != null) {
      emit(s.copyWith(
        coreBehavior: behavior,
        coreBehaviorIntensity: intensity,
      ));
    }
    _js(
      'window.neuraline.setCoreState("${behavior}", ${intensity.toStringAsFixed(2)})',
    );
  }

  String? _inferCoreAction(String input) {
    final lower = input.toLowerCase();
    if (lower.contains('trash')) return 'trash_note';
    if (lower.contains('search') || lower.contains('find')) {
      return 'search_memory';
    }
    if (lower.contains('create') || lower.contains('new note')) {
      return 'notes';
    }
    if (lower.contains('map') || lower.contains('focus')) {
      return 'maps_to';
    }
    return null;
  }

  String _buildCoreReply({
    required String input,
    required String workflowOverride,
    required String? actionIntent,
  }) {
    final workflowText = workflowOverride.trim();
    final overrideLead = workflowText.isEmpty
        ? ''
        : 'Workflow override active: "$workflowText". ';

    if (actionIntent != null) {
      return '${overrideLead}I detected an agentic intent for `$actionIntent`. MediaPipe tool execution is not wired yet, but this chat panel and the Three.js core-state bridge are ready for that next step. For now, I can keep the request in context and shape future responses around it.';
    }

    return '${overrideLead}I heard: "$input". The core chat panel is now wired into Neuraline, and this is where local MediaPipe streaming plus ObjectBox-backed actions will surface next.';
  }

  void _js(String script) {
    debugPrint('_js: ${script.length > 80 ? "${script.substring(0, 80)}…" : script}');
    sphereKey.currentState?.executeScript(script);
  }
}
