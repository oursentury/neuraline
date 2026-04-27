import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:neuraline/core/models/note.dart';
import 'package:neuraline/core/models/objectbox/repositories/note_repository.dart';
import 'package:neuraline/logic/llm_config.dart';
import 'package:neuraline/logic/neuraline_core_service.dart';
import 'package:neuraline/logic/neuraline_runtime.dart';
import 'package:neuraline/widgets/webview.dart';

bool _isAppFlowyJson(String content) {
  try {
    final json = jsonDecode(content);
    return json is Map && json.containsKey('document');
  } catch (_) {
    return false;
  }
}

String _plainTextToAppFlowyJson(String text) {
  final lines = text.split('\n').where((l) => l.isNotEmpty).toList();
  final children = lines.isEmpty
      ? [{'type': 'paragraph', 'children': [], 'attributes': {}, 'data': {'delta': []}}]
      : lines.map((line) => {
          'type': 'paragraph',
          'children': [],
          'attributes': {},
          'data': {'delta': [{'insert': '$line\n'}]},
        }).toList();

  return jsonEncode({
    'document': {        // ← keep the wrapper
      'type': 'page',
      'children': children,
    },
  });
}

String _extractPlainText(String appFlowyJson) {
  try {
    final doc = jsonDecode(appFlowyJson) as Map<String, dynamic>;
    final children = doc['document']?['children'] as List<dynamic>? ?? [];
    final buffer = StringBuffer();
    for (final child in children) {
      final delta = child['data']?['delta'] as List<dynamic>?;
      if (delta != null) {
        for (final op in delta) {
          final insert = op['insert'];
          if (insert is String) {
            buffer.write(insert);
          }
        }
      }
    }
    return buffer.toString();
  } catch (_) {
    return appFlowyJson;
  }
}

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

  const NeuralineChatMessage({required this.role, required this.text});
}

class _CoreActionOutcome {
  final bool executed;
  final String userFacingSummary;
  final String llmContext;

  const _CoreActionOutcome({
    required this.executed,
    required this.userFacingSummary,
    required this.llmContext,
  });
}

class NeuralineIsStarting extends NeuralineState {
  const NeuralineIsStarting() : super(showEditor: false);
}

class NeuralineCall {
  final String fn;
  final Map<String, dynamic> args;
  const NeuralineCall({required this.fn, required this.args});
}

class NeuralineResponseParser {
  static final _callPattern = RegExp(
    r'<neura:call>(.*?)</neura:call>',
    dotAll: true,
  );
  static final _channelPattern = RegExp(
    r'<\|channel>(.*?)<channel\|>',  // ← matches actual model output
    dotAll: true,
  );

  static String extractDisplayText(String raw) {
    var cleaned = raw.replaceAll(_callPattern, '');
    cleaned = cleaned.replaceAll(_channelPattern, '');
    return cleaned.trim();
  }

  static List<NeuralineCall> extractCalls(String raw) {
    final calls = <NeuralineCall>[];
    for (final match in _callPattern.allMatches(raw)) {
      final json = match.group(1)?.trim();
      if (json == null) continue;
      try {
        final decoded = jsonDecode(json) as Map<String, dynamic>;
        final fn = decoded['fn'] as String?;
        final args = decoded['args'] as Map<String, dynamic>? ?? {};
        if (fn != null) calls.add(NeuralineCall(fn: fn, args: args));
      } catch (_) {
        // Malformed call — skip silently
      }
    }
    return calls;
  }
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
  final bool isCoreReady;
  final bool isCoreDownloading;
  final double coreDownloadProgress;
  final String coreStatusMessage;
  final String? coreModelPath;
  final List<NeuralineChatMessage> chatMessages;
  final bool isGenerating;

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
    this.isCoreReady = false,
    this.isCoreDownloading = false,
    this.coreDownloadProgress = 0,
    this.coreStatusMessage = 'Checking Neuraline Core...',
    this.coreModelPath,
    this.chatMessages = const [],
    this.isGenerating = false,
  });

  NeuralineActive copyWith({
    bool? showEditor,
    bool? showChat,
    bool? showWorkflowOverride,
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
    bool? isCoreReady,
    bool? isCoreDownloading,
    double? coreDownloadProgress,
    String? coreStatusMessage,
    Object? coreModelPath = _keep,
    List<NeuralineChatMessage>? chatMessages,
    bool? isGenerating,
  }) {
    return NeuralineActive(
      showEditor: showEditor ?? this.showEditor,
      showChat: showChat ?? this.showChat,
      showWorkflowOverride: showWorkflowOverride ?? this.showWorkflowOverride,
      selectedNodeId: selectedNodeId == _keep
          ? this.selectedNodeId
          : selectedNodeId as int?,
      isTraversing: isTraversing ?? this.isTraversing,
      activeNoteId: activeNoteId == _keep
          ? this.activeNoteId
          : activeNoteId as int?,
      activeNoteContent: activeNoteContent == _keep
          ? this.activeNoteContent
          : activeNoteContent as String?,
      activeNoteTitle: activeNoteTitle == _keep
          ? this.activeNoteTitle
          : activeNoteTitle as String?,
      referenceCount: referenceCount == _keep
          ? this.referenceCount
          : referenceCount as int?,
      linkCount: linkCount == _keep ? this.linkCount : linkCount as int?,
      workflowOverride: workflowOverride ?? this.workflowOverride,
      coreBehavior: coreBehavior ?? this.coreBehavior,
      coreBehaviorIntensity:
          coreBehaviorIntensity ?? this.coreBehaviorIntensity,
      isCoreReady: isCoreReady ?? this.isCoreReady,
      isCoreDownloading: isCoreDownloading ?? this.isCoreDownloading,
      coreDownloadProgress:
          coreDownloadProgress ?? this.coreDownloadProgress,
      coreStatusMessage: coreStatusMessage ?? this.coreStatusMessage,
      coreModelPath: coreModelPath == _keep
          ? this.coreModelPath
          : coreModelPath as String?,
      chatMessages: chatMessages ?? this.chatMessages,
      isGenerating: isGenerating ?? this.isGenerating,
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
  final NeuralineCoreService _coreService = NeuralineCoreService();

  NeuralineCubit(this._repository, this.sphereKey)
    : super(const NeuralineIsStarting());

  Future<String> processToolCall(String fn, Map<String, dynamic> args) async {
    final call = NeuralineCall(fn: fn, args: args);
    await _dispatchCall(call);
    return 'OK';
  }

  // ── Lifecycle ───────────────────────────────────────────────────────────────

  /// Call once from the root widget after BLoC is provided.
  void initialize(BuildContext context) {
    emit(const NeuralineActive());
    _setCoreBehavior('neural_drift');
    unawaited(_bootstrapCore());
  }

  Future<void> _bootstrapCore() async {
    final s = _active;
    if (s == null) return;

    emit(
      s.copyWith(
        coreStatusMessage: 'Initializing Neuraline Core...',
        isCoreDownloading: false,
        coreDownloadProgress: 0,
      ),
    );

    _coreService.onToolCall = (fn, args) => processToolCall(fn, args);
    final snapshot = await _coreService.bootstrap();
    final current = _active;
    if (current == null) return;

    emit(
      current.copyWith(
        isCoreReady: snapshot.isReady,
        isCoreDownloading:
            snapshot.status == NeuralineCoreStatus.downloading,
        coreDownloadProgress: snapshot.progress,
        coreStatusMessage: snapshot.message,
        coreModelPath: snapshot.modelPath,
      ),
    );

    if (snapshot.status == NeuralineCoreStatus.downloadRequired) {
      unawaited(_ensureCoreDownloaded());
    }
  }

  Future<void> _ensureCoreDownloaded() async {
    final s = _active;
    if (s == null || s.isCoreReady || s.isCoreDownloading) return;

    emit(
      s.copyWith(
        isCoreDownloading: true,
        coreDownloadProgress: 0,
        coreStatusMessage:
            'Downloading ${LLMConfig.modelDisplayName} on first launch...',
      ),
    );

    final snapshot = await _coreService.downloadModel(
      onProgress: (progress) {
        final current = _active;
        if (current == null) return;
        emit(
          current.copyWith(
            isCoreReady: progress.isReady,
            isCoreDownloading:
                progress.status == NeuralineCoreStatus.downloading,
            coreDownloadProgress: progress.progress,
            coreStatusMessage: progress.message,
            coreModelPath: progress.modelPath,
          ),
        );
      },
    );

    final current = _active;
    if (current == null) return;
    emit(
      current.copyWith(
        isCoreReady: snapshot.isReady,
        isCoreDownloading: false,
        coreDownloadProgress: snapshot.progress,
        coreStatusMessage: snapshot.message,
        coreModelPath: snapshot.modelPath,
      ),
    );
  }

  // ── Note selection ──────────────────────────────────────────────────────────

  void selectNode(int id) {
    final s = _active;
    if (s == null) return;

    final note = _repository.getNote(id);
    if (note == null) {
      debugPrint('selectNode: note $id not found');
      return;
    }

    debugPrint(
      'selectNode: $id "${note.title}" (${note.contentJson.length} chars)',
    );

    _js('window.neuraline.selectNode("$id")');

    emit(
      s.copyWith(
        showEditor: true,
        showChat: false,
        showWorkflowOverride: false,
        selectedNodeId: id,
        activeNoteId: note.id,
        activeNoteContent: note.contentJson,
        activeNoteTitle: note.title,
        referenceCount: note.referencesOut.length,
        linkCount: note.referencesIn.length,
      ),
    );
  }

  void closeEditor() {
    final s = _active;
    if (s == null) return;
    _js('window.neuraline.clearSelectedNode()');
    emit(
      s.copyWith(
        showEditor: false,
        selectedNodeId: null,
        activeNoteId: null,
        activeNoteContent: null,
        activeNoteTitle: null,
      ),
    );
  }

  void openChat({bool openWorkflowOverride = false}) {
    final s = _active;
    if (s == null) return;

    final seededMessages = s.chatMessages.isEmpty
        ? [
            NeuralineChatMessage(
              role: 'assistant',
              text:
                  'Neuraline Core is awake. ${s.coreStatusMessage} I can create notes, focus nodes, trash the current note, and search your local memory graph.',
            ),
          ]
        : s.chatMessages;

    emit(
      s.copyWith(
        showEditor: false,
        showChat: true,
        showWorkflowOverride: openWorkflowOverride,
        chatMessages: seededMessages,
      ),
    );
    _setCoreBehavior('neural_drift');
  }

  void closeChat() {
    final s = _active;
    if (s == null) return;
    emit(s.copyWith(showChat: false, showWorkflowOverride: false));
    _setCoreBehavior('neural_drift');
  }

  void setWorkflowOverrideVisible(bool visible) {
    final s = _active;
    if (s == null) return;
    emit(
      s.copyWith(
        showChat: true,
        showEditor: false,
        showWorkflowOverride: visible,
      ),
    );
  }

  void updateWorkflowOverride(String value) {
    final s = _active;
    if (s == null) return;
    emit(s.copyWith(workflowOverride: value));
  }

  void retryCoreDownload() {
    unawaited(_ensureCoreDownloaded());
  }

  Future<void> sendChatMessage(String input) async {
    final s = _active;
    if (s == null) return;

    // Prevent overlapping queries
    if (s.isGenerating) return;

    final trimmed = input.trim();
    if (trimmed.isEmpty) return;

    // Session compaction for long conversations
    await _maybeCompactHistory();

    final withUserMessage = [
      ...s.chatMessages,
      NeuralineChatMessage(role: 'user', text: trimmed),
      const NeuralineChatMessage(role: 'assistant', text: ''),
    ];

    emit(
      s.copyWith(
        showChat: true,
        showEditor: false,
        chatMessages: withUserMessage,
        isGenerating: true,
      ),
    );
    _setCoreBehavior('neural_fire', intensity: 1.05);

    if (!s.isCoreReady) {
      if (!s.isCoreDownloading) {
        unawaited(_ensureCoreDownloaded());
      }
      final fallbackReply = await _handleCorePrompt(
        input: trimmed,
        workflowOverride: s.workflowOverride,
      );
      _replaceLastAssistantMessage(fallbackReply);
      await Future.delayed(const Duration(milliseconds: 250));
      _setCoreBehavior('neural_drift');
      emit(_active!.copyWith(isGenerating: false));
      return;
    }

    final prompt = _buildCorePrompt(
      input: trimmed,
      workflowOverride: s.workflowOverride,
    );

    // Build history from prior chat messages (exclude the just-added empty assistant message)
    final history = s.chatMessages
        .where((m) => m.role != 'assistant' || m.text.isNotEmpty)
        .toList();

    final trimmedHistory = history.length > 6
        ? history.sublist(history.length - 6)
        : history;

    final historyForLLM = trimmedHistory
        .map((m) => {'role': m.role, 'content': m.text})
        .toList();

    try {
      final rawReply = StringBuffer();
      final thinkingAll = StringBuffer();

      // Flush thinking blocks and content streams progressively
      void pushUIUpdate() {
        final thinkingText = thinkingAll.toString();
        final rawText = rawReply.toString();
        final cleanRawText = NeuralineResponseParser.extractDisplayText(rawText);

        final formattedThinking = thinkingText.trim().isNotEmpty
            ? '${_formatThinkingBloc(thinkingText)}\n\n'
            : '';

        _replaceLastAssistantMessage('$formattedThinking$cleanRawText');
      }

      await for (final response in _coreService.generateResponse(prompt, history: historyForLLM)) {
        if (response.kind == NeuralineCoreChunkKind.thinking) {
          thinkingAll.write(response.text);
          pushUIUpdate();
        } else {
          rawReply.write(response.text);
          pushUIUpdate();
        }
      }

      final cleanRawReply = NeuralineResponseParser.extractDisplayText(rawReply.toString());
      final calls = NeuralineResponseParser.extractCalls(rawReply.toString());

      final reply = _finalizeCoreReply(
        cleanRawReply,
        fallback: await _handleCorePrompt(
          input: trimmed,
          workflowOverride: s.workflowOverride,
        ),
      );

      final finalThinking = thinkingAll.toString().trim().isNotEmpty
          ? '${_formatThinkingBloc(thinkingAll.toString())}\n\n'
          : '';

      _replaceLastAssistantMessage('$finalThinking$reply');

      // Execute calls silently
      for (final call in calls) {
        unawaited(_dispatchCall(call));
      }
    } catch (e) {
      final current = _active;
      if (current != null) {
        emit(
          current.copyWith(
            isCoreReady: false,
            coreStatusMessage:
                'Neuraline Core backend hit an error and is restarting...',
          ),
        );
      }
      unawaited(_bootstrapCore());

      final fallbackReply = await _handleCorePrompt(
        input: trimmed,
        workflowOverride: s.workflowOverride,
      );
      _replaceLastAssistantMessage(fallbackReply);
    }

    await Future.delayed(const Duration(milliseconds: 250));
    _setCoreBehavior('neural_drift');
    emit(_active!.copyWith(isGenerating: false));
  }

  // ── Note CRUD ───────────────────────────────────────────────────────────────

  void createNewNote({String title = 'Untitled'}) {
    final s = _active;
    if (s == null) return;

    final note = _repository.createNote(title: title, contentJson: '');
    debugPrint('createNewNote: id=${note.id}');

    emit(
      s.copyWith(
        showEditor: true,
        showChat: false,
        showWorkflowOverride: false,
        selectedNodeId: note.id,
        activeNoteId: note.id,
        activeNoteContent: note.contentJson,
        activeNoteTitle: note.title,
        referenceCount: note.referencesOut.length,
        linkCount: note.referencesIn.length,
        coreBehavior: 'neural_drift',
        coreBehaviorIntensity: 1.0,
      ),
    );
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
      emit(
        s.copyWith(
          activeNoteTitle: note?.title,
          activeNoteContent: note?.contentJson,
        ),
      );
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
      emit(
        s.copyWith(
          showEditor: false,
          selectedNodeId: null,
          activeNoteId: null,
          activeNoteContent: null,
          activeNoteTitle: null,
          referenceCount: 0,
          linkCount: 0,
        ),
      );
    }
  }

  void saveNote({int? noteId, String? title, String? contentJson}) {
    final s = _active;
    final targetId = noteId ?? s?.activeNoteId ?? s?.selectedNodeId;
    if (s == null || targetId == null) return;

    final note = _repository.getNote(targetId);
    if (note == null) return;

    if (title != null) note.title = title;
    if (contentJson != null) {
      final trimmed = contentJson.trim();
      if (trimmed.isEmpty) {
        note.contentJson = '';
      } else if (_isAppFlowyJson(trimmed)) {
        note.contentJson = trimmed; // already correct format
      } else {
        note.contentJson = _plainTextToAppFlowyJson(trimmed); // convert plain text
      }
    }
    note.lastModified = DateTime.now();
    _repository.saveNote(note);

    debugPrint(
      'saveNote: id=${note.id} title="${note.title}" (${note.contentJson.length} chars)',
    );

    emit(
      s.copyWith(
        activeNoteTitle: title ?? s.activeNoteTitle,
        activeNoteContent: contentJson ?? s.activeNoteContent,
      ),
    );

    _updateNodeInSphere(note.id);
  }

  void updateActiveNoteContent(String contentJson) {
    final s = _active;
    if (s == null || s.activeNoteId == null) return;
    final trimmed = contentJson.trim();
    final normalized = _isAppFlowyJson(trimmed)
        ? trimmed
        : _plainTextToAppFlowyJson(trimmed);
    _repository.updateNoteContent(s.activeNoteId!, normalized);
    emit(s.copyWith(activeNoteContent: normalized));
  }

  // ── LLM / AI traversal ─────────────────────────────────────────────────────

  void _enterTraverseMode() {
    _setCoreBehavior('traversing', intensity: 1.2);
    _js('window.neuraline.setTraverseMode(true)');
  }

  void _exitTraverseMode() {
    _setCoreBehavior('neural_fire');
    _js('window.neuraline.setTraverseMode(false)');
  }

  Future<List<NeuralineNote>> aiSearchTraverse(String userQuery, {int limit = 4}) async {
    final s = _active;
    if (s == null || s.isTraversing) return const [];

    final matches = _searchNotes(userQuery, limit: limit);
    if (matches.isEmpty) {
      _js('window.neuraline.setTraversed([])');
      _exitTraverseMode();
      return const [];
    }

    _setCoreBehavior('traversing', intensity: 1.1);
    emit(
      s.copyWith(
        isTraversing: true,
        coreBehavior: 'traversing',
        coreBehaviorIntensity: 1.1,
      ),
    );

    final neuralPath = matches.reversed.map((note) => note.id).toList();
    _js('window.neuraline.setTraversed(${jsonEncode(neuralPath)})');

    await Future.delayed(
      Duration(milliseconds: matches.length > 1 ? 1500 : 900),
    );

    _setCoreBehavior('neural_fire');
    _js('window.neuraline.focusNode("${neuralPath.last}")');
    _js('window.neuraline.setTraversed([])');

    final current = _active;
    final bestMatch = matches.first;
    if (current == null) return matches;

    emit(
      current.copyWith(
        isTraversing: false,
        selectedNodeId: bestMatch.id,
        showEditor: true,
        showChat: false,
        showWorkflowOverride: false,
        activeNoteId: bestMatch.id,
        activeNoteTitle: bestMatch.title,
        activeNoteContent: bestMatch.contentJson,
        referenceCount: bestMatch.referencesOut.length,
        linkCount: bestMatch.referencesIn.length,
        coreBehavior: 'neural_fire',
        coreBehaviorIntensity: 1.0,
      ),
    );
    _js('window.neuraline.selectNode("${bestMatch.id}")');
    return matches;
  }

  // ── Sphere controls ─────────────────────────────────────────────────────────

  void setFlattened(bool v) => _js('window.neuraline.setFlattened($v)');
  void setAutoRotate(bool v) => _js('window.neuraline.setAutoRotate($v)');
  void setDim(bool v) => _js('window.neuraline.setDim($v)');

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
      emit(
        s.copyWith(coreBehavior: behavior, coreBehaviorIntensity: intensity),
      );
    }
    _js(
      'window.neuraline.setCoreState("$behavior", ${intensity.toStringAsFixed(2)})',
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
  }) {
    final workflowText = workflowOverride.trim();
    final overrideLead = workflowText.isEmpty
        ? ''
        : 'Workflow override active: "$workflowText". ';
    final coreLead = _active?.isCoreReady == true
        ? ''
        : '${_active?.coreStatusMessage ?? "Neuraline Core is still preparing."} ';

    final suggestions = _searchNotes(input, limit: 2);
    if (suggestions.isNotEmpty) {
      final preview = suggestions
          .map((note) => '#${note.id} "${note.title}"')
          .join(', ');
      return '$overrideLead$coreLead'
          'I heard: "$input". Closest local matches: $preview. Ask me to focus, trash, or create from here.';
    }

    return '$overrideLead$coreLead'
        'I heard: "$input". I can create a note, focus a node, trash the current note, or search the local graph.';
  }

  Future<String> _handleCorePrompt({
    required String input,
    required String workflowOverride,
  }) async {
    final workflowText = workflowOverride.trim();
    final overrideLead = workflowText.isEmpty
        ? ''
        : 'Workflow override active: "$workflowText". ';
    final coreLead = _active?.isCoreReady == true
        ? ''
        : '${_active?.coreStatusMessage ?? "Neuraline Core is still preparing."} ';

    return _buildCoreReply(
      input: input,
      workflowOverride: workflowOverride,
    );
  }

  Future<_CoreActionOutcome?> _performCoreAction({
    required String input,
    required String actionIntent,
  }) async {
    switch (actionIntent) {
      case 'notes':
        final title = _extractNoteTitle(input);
        createNewNote(title: title);
        final created = _active?.activeNoteId;
        return _CoreActionOutcome(
          executed: true,
          userFacingSummary: 'Created "$title" and spawned it into the sphere.',
          llmContext:
              'Action completed: created note ${created == null ? "" : "#$created "}with title "$title".',
        );
      case 'trash_note':
        final note = _resolveNoteFromInput(input);
        if (note == null) {
          return const _CoreActionOutcome(
            executed: false,
            userFacingSummary:
                'I still need the note id, exact title, or a selected note before I can trash it.',
            llmContext:
                'Action blocked: trash_note requested but no note could be resolved from the user request.',
          );
        }
        if (note.isTrashed) {
          return _CoreActionOutcome(
            executed: false,
            userFacingSummary: '"${note.title}" is already trashed.',
            llmContext:
                'Action not needed: note #${note.id} "${note.title}" was already trashed.',
          );
        }
        trashNote(note.id);
        return _CoreActionOutcome(
          executed: true,
          userFacingSummary: 'Moved "${note.title}" to trash.',
          llmContext:
              'Action completed: trashed note #${note.id} "${note.title}".',
        );
      case 'maps_to':
        final note = _resolveNoteFromInput(input);
        if (note == null) {
          return const _CoreActionOutcome(
            executed: false,
            userFacingSummary:
                'I still need the note id, exact title, or a selected note before I can focus it.',
            llmContext:
                'Action blocked: maps_to requested but no note could be resolved from the user request.',
          );
        }
        selectNode(note.id);
        return _CoreActionOutcome(
          executed: true,
          userFacingSummary: 'Focused "${note.title}" and opened it.',
          llmContext:
              'Action completed: focused note #${note.id} "${note.title}" and opened the editor.',
        );
      case 'search_memory':
        final matches = await aiSearchTraverse(input);
        if (matches.isEmpty) {
          return _CoreActionOutcome(
            executed: false,
            userFacingSummary:
                'I could not find a local note that matches "$input".',
            llmContext:
                'Action completed with no results: search_memory found no local notes for "$input".',
          );
        }
        final summary = matches
            .take(3)
            .map((note) => '#${note.id} "${note.title}"')
            .join(', ');
        return _CoreActionOutcome(
          executed: true,
          userFacingSummary:
              'I traced ${matches.length} likely ${matches.length == 1 ? "match" : "matches"} and focused the strongest one. Closest notes: $summary.',
          llmContext:
              'Action completed: search_memory found ${matches.length} matches and focused #${matches.first.id} "${matches.first.title}". Closest matches: $summary.',
        );
      default:
        return null;
    }
  }

  String _buildCorePrompt({
    required String input,
    required String workflowOverride,
  }) {
    final activeId = _active?.activeNoteId ?? _active?.selectedNodeId;
    final activeNote = activeId == null ? null : _repository.getNote(activeId);
    final relevantNotes = _searchNotes(input, limit: 3);
    final allNotes = _repository.getAllNotes();
    final prompt = StringBuffer();

    prompt.writeln('User request: $input');

    if (workflowOverride.trim().isNotEmpty) {
      prompt.writeln('Workflow override: ${workflowOverride.trim()}');
    }

    // Active note — only inject if one is open
    if (activeNote != null) {
      prompt.writeln('Active note: #${activeNote.id} "${activeNote.title}"'
          ' links_out=${activeNote.referencesOut.length}'
          ' links_in=${activeNote.referencesIn.length}');
      if (activeNote.contentJson.isNotEmpty) {
        final text = _extractPlainText(activeNote.contentJson);
        final excerpt = text.length > 200 ? '${text.substring(0, 200)}…' : text;
        prompt.writeln('Content: $excerpt');
      }
    } else {
      prompt.writeln('Active note: none.');
    }

    // Only inject linked notes — skip full graph dump
    final linkedNotes = allNotes.where((n) =>
        n.referencesOut.isNotEmpty || n.referencesIn.isNotEmpty).take(5);
    if (linkedNotes.isNotEmpty) {
      prompt.writeln('Linked notes: ${linkedNotes.map((n) => '#${n.id} "${n.title}"').join(', ')}');
    }

    // Orphans — just IDs and titles, no extra fields
    final orphans = allNotes.where((n) =>
        n.referencesOut.isEmpty && n.referencesIn.isEmpty && !n.isTrashed).take(5);
    if (orphans.isNotEmpty) {
      prompt.writeln('Orphaned: ${orphans.map((n) => '#${n.id} "${n.title}"').join(', ')}');
    }

    // Relevant notes for this query
    if (relevantNotes.isNotEmpty) {
      prompt.writeln('Relevant: ${relevantNotes.map((n) => '#${n.id} "${n.title}"').join(', ')}');
    }

    prompt.writeln(
      'Respond in concise sentences. Keep the local context above in memory. If the app already completed an action, acknowledge the result and guide the user to the next useful step.',
    );
    return prompt.toString();
  }

  String _finalizeCoreReply(String raw, {required String fallback}) {
    final cleaned = raw
        .replaceAll(RegExp(r' {2,}'), ' ')
        .replaceAll(RegExp(r'\n{3,}'), '\n\n')
        .replaceAll(RegExp(r' +([,.!?])'), r'$1')
        .trim();
    return cleaned.isEmpty ? fallback : cleaned;
  }

  static const int _compactionThreshold = 12;
  static const int _keepRecentMessages = 4;

  Future<void> _maybeCompactHistory() async {
    final s = _active;
    if (s == null || !s.isCoreReady) return;
    if (s.chatMessages.length < _compactionThreshold) return;

    final toSummarize = s.chatMessages
        .sublist(0, s.chatMessages.length - _keepRecentMessages);
    final toKeep = s.chatMessages
        .sublist(s.chatMessages.length - _keepRecentMessages);

    final transcript = toSummarize
        .where((m) => m.text.isNotEmpty)
        .map((m) => '${m.role}: ${m.text}')
        .join('\n');

    const summaryPrompt =
        'Summarize this conversation in 3-4 sentences. Capture: user goals, actions taken, decisions made, open threads. Be terse — this summary replaces the full history.\n\n';

    try {
      final buffer = StringBuffer();
      await for (final chunk in _coreService.generateResponse(
        summaryPrompt + transcript,
        history: const [],
      )) {
        if (chunk.kind == NeuralineCoreChunkKind.text) {
          buffer.write(chunk.text);
        }
      }

      final summary = buffer.toString().trim();
      if (summary.isEmpty) return;

      final compacted = [
        NeuralineChatMessage(
          role: 'assistant',
          text: '[Earlier context summarized]: $summary',
        ),
        ...toKeep,
      ];

      emit(s.copyWith(chatMessages: compacted));
      debugPrint('Neuraline: compacted ${toSummarize.length} messages into summary');
    } catch (e) {
      debugPrint('Neuraline: compaction failed: $e');
    }
  }

  void _replaceLastAssistantMessage(String text) {
    final current = _active;
    if (current == null) return;

    final trimmed = text.trimLeft();
    final messages = [...current.chatMessages];
    if (messages.isNotEmpty && messages.last.role == 'assistant') {
      messages[messages.length - 1] = NeuralineChatMessage(
        role: 'assistant',
        text: trimmed,
      );
    } else {
      messages.add(NeuralineChatMessage(role: 'assistant', text: trimmed));
    }

    emit(current.copyWith(chatMessages: messages));
  }

  NeuralineNote? _resolveNoteFromInput(String input) {
    final lower = input.toLowerCase();
    if (RegExp(r'\b(this|current|selected)\b').hasMatch(lower)) {
      final activeId = _active?.activeNoteId ?? _active?.selectedNodeId;
      if (activeId != null) {
        final activeNote = _repository.getNote(activeId);
        if (activeNote != null) return activeNote;
      }
    }

    final idMatch = RegExp(r'\b\d+\b').firstMatch(input);
    if (idMatch != null) {
      final id = int.tryParse(idMatch.group(0)!);
      if (id != null) {
        final note = _repository.getNote(id);
        if (note != null) return note;
      }
    }

    final query = _cleanLookupQuery(input);
    final matches = _searchNotes(query.isEmpty ? input : query, limit: 1);
    return matches.isEmpty ? null : matches.first;
  }

  List<NeuralineNote> _searchNotes(String query, {int limit = 5}) {
    final cleanedQuery = _cleanLookupQuery(query);
    final normalizedQuery = cleanedQuery.isEmpty ? query : cleanedQuery;
    final normalized = normalizedQuery.toLowerCase().trim();
    if (normalized.isEmpty) return const [];

    final tokens = normalized
        .split(RegExp(r'\s+'))
        .where((token) => token.isNotEmpty)
        .toList();
    if (tokens.isEmpty) return const [];

    final candidates = <({NeuralineNote note, double score})>[];
    for (final note in _repository.getAllNotes()) {
      if (note.isTrashed) continue;

      final title = note.title.toLowerCase();
      final content = note.contentJson.toLowerCase();
      var score = 0.0;

      if (title.contains(normalized)) score += 8.0;
      if (content.contains(normalized)) score += 3.0;

      for (final token in tokens) {
        if (note.id.toString() == token) score += 12.0;
        if (title.contains(token)) score += 2.5;
        if (content.contains(token)) score += 1.0;
      }

      if (score > 0) {
        candidates.add((note: note, score: score));
      }
    }

    candidates.sort((a, b) {
      final scoreCompare = b.score.compareTo(a.score);
      if (scoreCompare != 0) return scoreCompare;
      return b.note.lastModified.compareTo(a.note.lastModified);
    });

    return candidates.take(limit).map((entry) => entry.note).toList();
  }

  String _cleanLookupQuery(String input) {
    return input
        .toLowerCase()
        .replaceAll(
          RegExp(
            r'\b(please|can|you|create|make|new|note|search|find|for|about|focus|map|open|show|trash|the|a|an|to|on|called|named)\b',
          ),
          ' ',
        )
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  String _extractNoteTitle(String input) {
    if (input.trim().isEmpty) return 'Untitled';

    // Define the patterns
    final quoteRegex = RegExp('"([^"]+)"|\\\'([^\\\']+)\\\'');
    final namedRegex = RegExp(
      r'(?:called|named|title(?:d)?|label(?:ed)?)\s+(.+?)(?=\s+with|\s+and|\.|$)',
      caseSensitive: false,
    );

    // 1. Try Quoted Text
    // We call firstMatch(input) to get a RegExpMatch object
    final Iterable<RegExpMatch> quoteMatches = quoteRegex.allMatches(input);
    if (quoteMatches.isNotEmpty) {
      final match = quoteMatches.first;
      // .group() is called on the MATCH, not the regex pattern
      final quotedTitle = match.group(1) ?? match.group(2);
      if (quotedTitle != null && quotedTitle.trim().isNotEmpty) {
        return quotedTitle.trim();
      }
    }

    // 2. Try Named Keywords
    final namedMatch = namedRegex.firstMatch(input);
    if (namedMatch != null) {
      final namedTitle = namedMatch.group(1)?.trim();
      if (namedTitle != null && namedTitle.isNotEmpty) {
        return _sanitize(namedTitle);
      }
    }

    // 3. Fallback: Clean start of string
    String cleaned = input.replaceAll(
      RegExp(
        r'^\b(create|make|add|start|open|a|an|new|note|write)\b\s*',
        caseSensitive: false,
      ),
      '',
    ).trim();

    final result = _sanitize(cleaned);
    return result.isEmpty ? 'Untitled' : result;
  }


  /// Helper to strip trailing punctuation and extra whitespace
  String _sanitize(String text) {
    return text
        .replaceAll(RegExp(r'[.?!]+$'), '') // Remove trailing punctuation
        .replaceAll(RegExp(r'\s+'), ' ')     // Collapse multiple spaces
        .trim();
  }

  void _js(String script) {
    debugPrint(
      '_js: ${script.length > 80 ? "${script.substring(0, 80)}…" : script}',
    );
    sphereKey.currentState?.executeScript(script);
  }

  // Think formatter: formats thinking into a clean, narrative blockquote
  String _formatThinkingBloc(String text) {
    if (text.trim().isEmpty) return '> *Thinking...*';

    // Add GitHub Flavored Markdown blockquote to every line of the thinking text
    final blockquoted = text
        .split('\n')
        .map((line) => '> $line')
        .join('\n');

    return '> **Window:**\n$blockquoted';
  }

  /// Summarizes the current session and stores it for cross-session memory
  /// Call this manually when the app is closing, or hook into app lifecycle
  Future<void> onAppClosing() async {
    final s = _active;
    if (s == null || s.chatMessages.isEmpty) return;
    if (!s.isCoreReady) return; // Skip if server already shut down

    final summaryMessages = s.chatMessages
        .where((m) => m.text.isNotEmpty)
        .take(20)
        .map((m) => '${m.role}: ${m.text}')
        .join('\n');

    final prompt = '''
Summarize this conversation session concisely. Capture:
- Key user intents or goals expressed
- Any preferences or patterns observed in user behavior
- Important decisions, notes created/modified, or actions taken
- Any follow-up needed or unresolved items

Session messages:
$summaryMessages

Respond in 2-4 bullet-like lines (use dashes).''';

    try {
      final summaryBuffer = StringBuffer();
      await for (final chunk in _coreService.generateResponse(prompt, history: const [])) {
        if (chunk.kind == NeuralineCoreChunkKind.text) {
          summaryBuffer.write(chunk.text);
        }
      }
      final summary = summaryBuffer.toString().trim();
      if (summary.isEmpty) return;

      final dir = Directory('${Directory.current.path}/sessions');
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final file = File('${dir.path}/session_$timestamp.json');
      await file.writeAsString(jsonEncode({
        'timestamp': DateTime.now().toIso8601String(),
        'summary': summary,
      }));
    } catch (e) {
      debugPrint('Failed to summarize session: $e');
    }
  }

  Future<void> _dispatchCall(NeuralineCall call) async {
    switch (call.fn) {
      case 'create_note':
        final title = call.args['title'] as String? ?? 'Untitled';
        createNewNote(title: title);
        break;
      case 'trash_note':
        final id = call.args['id'];
        if (id is int) trashNote(id);
        else if (id is String && int.tryParse(id) != null) trashNote(int.parse(id)!);
        break;
      case 'restore_note':
        final id = call.args['id'];
        if (id is int) restoreNote(id);
        else if (id is String && int.tryParse(id) != null) restoreNote(int.parse(id)!);
        break;
      case 'delete_note':
        final id = call.args['id'];
        if (id is int) deleteNote(id);
        else if (id is String && int.tryParse(id) != null) deleteNote(int.parse(id)!);
        break;
      case 'save_note':
        final title = call.args['title'] as String?;
        final content = call.args['content'] as String?;
        final idArg = call.args['id'];
        final noteId = idArg is int ? idArg : (int.tryParse(idArg.toString()));
        if (noteId != null) {
          final note = _repository.getNote(noteId);
          if (note != null) {
            if (title != null) note.title = title;
            if (content != null) {
              note.contentJson = content.startsWith('{')
                  ? content
                  : _plainTextToAppFlowyJson(content);
            }
            note.lastModified = DateTime.now();
            _repository.saveNote(note);
            debugPrint('Neuraline: save_note #$noteId "${note.title}"');
          }
        } else {
          saveNote(title: title, contentJson: content);
        }
        break;
      case 'search_notes': {
        final query = call.args['query'] as String?;
        final limit = call.args['limit'] as int? ?? 5;
        final tags = call.args['tags'] as List<dynamic>?;
        if (query != null) {
          _enterTraverseMode();
          await aiSearchTraverse(query, limit: limit);
        }
        break;
      }
      case 'focus_node':
        final id = call.args['id'];
        if (id is int) selectNode(id);
        else if (id is String && int.tryParse(id) != null) selectNode(int.parse(id)!);
        break;
      case 'read_note': {
        final id = call.args['id'];
        final noteId = id is int ? id : (int.tryParse(id.toString()));
        if (noteId != null) {
          final note = _repository.getNote(noteId);
          if (note != null) {
            final text = _extractPlainText(note.contentJson);
            debugPrint('Neuraline: read_note #$noteId "${note.title}" (${text.length} chars)');
          }
        }
        break;
      }
      case 'close_editor':
        closeEditor();
        break;
      case 'set_flattened':
        final value = call.args['value'];
        if (value is bool) setFlattened(value);
        break;
      case 'set_auto_rotate':
        final value = call.args['value'];
        if (value is bool) setAutoRotate(value);
        break;
      case 'set_dim':
        final value = call.args['value'];
        if (value is bool) setDim(value);
        break;
      case 'get_note':
        final id = call.args['id'];
        final noteId = id is int ? id : (int.tryParse(id.toString()));
        if (noteId != null) {
          final note = _repository.getNote(noteId);
          if (note != null) {
            debugPrint('Neuraline: get_note returned ${note.title}');
          }
        }
        break;
      case 'get_all_notes':
        final notes = _repository.getAllNotes();
        debugPrint('Neuraline: get_all_notes returned ${notes.length} notes');
        break;
      case 'summarize_notes':
        final notes = _repository.getAllNotes();
        final summary = StringBuffer();
        summary.writeln('You have ${notes.length} notes:');
        for (final n in notes.take(5)) {
          summary.writeln('- ${n.title}');
        }
        if (notes.length > 5) {
          summary.writeln('... and ${notes.length - 5} more');
        }
        debugPrint('Neuraline: summarize_notes -> ${summary.toString()}');
        break;
      case 'open_note':
        final id = call.args['id'];
        final noteId = id is int ? id : (int.tryParse(id.toString()));
        if (noteId != null) {
          selectNode(noteId);
        }
        break;
      case 'get_trash':
        // Query trashed notes - using manual filter for now
        final allNotes = _repository.getAllNotes();
        final trashed = allNotes.where((n) => n.isTrashed).toList();
        debugPrint('Neuraline: get_trash found ${trashed.length} notes');
        break;
      case 'favorite_note':
        final id = call.args['id'];
        final noteId = id is int ? id : (int.tryParse(id.toString()));
        if (noteId != null) {
          final note = _repository.getNote(noteId);
          if (note != null) {
            note.isFavorite = true;
            _repository.saveNote(note);
          }
        }
        break;
      case 'unfavorite_note':
        final id = call.args['id'];
        final noteId = id is int ? id : (int.tryParse(id.toString()));
        if (noteId != null) {
          final note = _repository.getNote(noteId);
          if (note != null) {
            note.isFavorite = false;
            _repository.saveNote(note);
          }
        }
        break;
      case 'get_backlinks':
        final id = call.args['id'];
        final noteId = id is int ? id : (int.tryParse(id.toString()));
        if (noteId != null) {
          final backlinks = _repository.getBacklinks(noteId);
          debugPrint('Neuraline: get_backlinks found ${backlinks.length} references');
        }
        break;
case 'link_notes':
        final sourceId = call.args['source_id'];
        final targetId = call.args['target_id'];
        final relation = call.args['relation'] as String?;
        final src = sourceId is int ? sourceId : (int.tryParse(sourceId.toString()));
        final tgt = targetId is int ? targetId : (int.tryParse(targetId.toString()));
        if (src != null && tgt != null) {
          final source = _repository.getNote(src);
          final target = _repository.getNote(tgt);
          if (source != null && target != null) {
            _repository.linkNotes(source: source, target: target);
          }
        }
        break;
      case 'update_note':
        final id = call.args['id'];
        final noteId = id is int ? id : int.tryParse(id.toString());
        if (noteId != null) {
          final note = _repository.getNote(noteId);
          if (note != null) {
            final title = call.args['title'] as String?;
            final content = call.args['content'] as String?;
            final appendText = call.args['append'] as String?;

            if (title != null) note.title = title;

            if (appendText != null) {
              if (note.contentJson.isEmpty) {
                note.contentJson = _plainTextToAppFlowyJson(appendText);
              } else {
                try {
                  final existing = jsonDecode(note.contentJson) as Map<String, dynamic>;
                  final existingChildren = List<dynamic>.from(
                      existing['document']?['children'] ?? []);

                  // Build new paragraph nodes from append text
                  final newChildren = appendText
                      .split('\n')
                      .where((l) => l.isNotEmpty)
                      .map((line) => {
                        'type': 'paragraph',
                        'children': [],
                        'attributes': {},
                        'data': {'delta': [{'insert': '$line\n'}]},
                      }).toList();

                  existingChildren.addAll(newChildren);
                  note.contentJson = jsonEncode({
                    'document': {
                      'type': 'page',
                      'children': existingChildren,
                    },
                  });
                } catch (_) {
                  note.contentJson = _plainTextToAppFlowyJson(appendText);
                }
              }
            } else if (content != null) {
              note.contentJson = _isAppFlowyJson(content)
                  ? content
                  : _plainTextToAppFlowyJson(content);
            }

            note.lastModified = DateTime.now();
            _repository.saveNote(note);
            _updateNodeInSphere(noteId);

            final s = _active;
            if (s != null && s.activeNoteId == noteId) {
              emit(s.copyWith(activeNoteContent: note.contentJson));
            }
          }
        }
        break;
      case 'read_note':
        final id = call.args['id'];
        final noteId = id is int ? id : (int.tryParse(id.toString()));
        if (noteId != null) {
          final note = _repository.getNote(noteId);
          if (note != null) {
            debugPrint('Neuraline: read_note ${note.id} "${note.title}": ${note.contentJson}');
          }
        }
        break;
      case 'create_task':
        final title = call.args['title'] as String? ?? 'New Task';
        final deadline = call.args['deadline'] as String?;
        final priority = call.args['priority'] as String? ?? 'medium';
        final linkedNoteId = call.args['linked_note_id'];
        final noteId = linkedNoteId is int ? linkedNoteId : (int.tryParse(linkedNoteId.toString()));
        // Create task as a note with special marker
        final taskNote = _repository.createNote(
          title: '[TASK] $title',
          contentJson: jsonEncode({
            'type': 'task',
            'deadline': deadline,
            'priority': priority,
            'completed': false,
            'linkedNoteId': noteId,
          }),
        );
        _setCoreBehavior('neural_fire');
        debugPrint('Neuraline: created_task "${taskNote.title}"');
        break;
      case 'complete_task':
        final id = call.args['id'];
        final noteId = id is int ? id : (int.tryParse(id.toString()));
        if (noteId != null) {
          final note = _repository.getNote(noteId);
          if (note != null && note.title.startsWith('[TASK]')) {
            final content = jsonDecode(note.contentJson) as Map<String, dynamic>;
            content['completed'] = true;
            note.contentJson = jsonEncode(content);
            _repository.saveNote(note);
            _setCoreBehavior('neural_sync');
          }
        }
        break;
      case 'set_goal':
        final title = call.args['title'] as String? ?? 'New Goal';
        final description = call.args['description'] as String?;
        final deadline = call.args['deadline'] as String?;
        final id = call.args['id'];
        final goalId = id is int ? id : (int.tryParse(id.toString()));
        if (goalId != null) {
          final note = _repository.getNote(goalId);
          if (note != null) {
            if (title != null) note.title = '[GOAL] $title';
            note.contentJson = jsonEncode({
              'type': 'goal',
              'description': description,
              'deadline': deadline,
            });
            _repository.saveNote(note);
          }
        } else {
          _repository.createNote(
            title: '[GOAL] $title',
            contentJson: jsonEncode({
              'type': 'goal',
              'description': description,
              'deadline': deadline,
            }),
          );
          _setCoreBehavior('neural_fire');
        }
        break;
      case 'navigate':
        final view = call.args['view'] as String?;
        final noteId = call.args['note_id'];
        final nid = noteId is int ? noteId : (int.tryParse(noteId.toString()));
        if (view != null) {
          switch (view) {
            case 'notes':
              closeEditor();
              break;
            case 'tasks':
            case 'goals':
            case 'graph':
            case 'home':
              closeEditor();
              break;
            case 'focus':
              if (nid != null) selectNode(nid);
              break;
            case 'search':
              // Open search - handled by chat
              break;
          }
        }
        break;
      case 'start_focus':
        final duration = call.args['duration_minutes'] as int? ?? 25;
        final noteId = call.args['note_id'];
        final label = call.args['label'] as String?;
        final nid = noteId is int ? noteId : (int.tryParse(noteId.toString()));
        _setCoreBehavior('neural_fire');
        debugPrint('Neuraline: focus session $duration min${label != null ? ' ($label)' : ''}${nid != null ? ' on note $nid' : ''}');
        break;
      default:
        debugPrint('Neuraline: unknown function ${call.fn}');
    }
  }

  @override
  Future<void> close() async {
    await onAppClosing();
    await _coreService.dispose();
    await super.close();
  }
}
