import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'dart:typed_data';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_gemma/flutter_gemma.dart';
import 'package:neuraline/logic/llm_config.dart';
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

  const NeuralineChatMessage({required this.role, required this.text});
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
      chatMessages: chatMessages ?? this.chatMessages,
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
  int _llmInitRetries = 0;

  NeuralineCubit(this._repository, this.sphereKey)
    : super(const NeuralineIsStarting());

  InferenceChat? _llmChat;
  bool _llmReady = false;

  // ── Lifecycle ───────────────────────────────────────────────────────────────

  /// Call once from the root widget after BLoC is provided.
  void initialize(BuildContext context) {
    emit(const NeuralineActive());
    _setCoreBehavior('neural_drift');

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initializeLLM();
    });
  }

  // ── LLM Initialization ──────────────────────────────────────────────────────

  Future<void> _initializeLLM() async {
    try {
      debugPrint('Neuraline: Starting LLM initialization...');

      // Resolve the stable, persistent model path once.
      // This path lives in the app's support directory — it survives hot
      // restarts, rebuilds, and OS reboots. Never use the build output
      // /data/ folder: Flutter can wipe it at any time.
      final modelPath = await LLMConfig.getModelPath();
      debugPrint('Neuraline: Stable model path: $modelPath');

      // Ensure the model file is physically present before touching flutter_gemma.
      // We check the file directly rather than trusting UnifiedModelManager's
      // registry, which can report "installed" even after the file is gone.
      final modelFile = File(modelPath);
      if (!modelFile.existsSync()) {
        debugPrint('Neuraline: Model not found — installing...');
        await _installModel(modelPath);
      } else {
        debugPrint('Neuraline: Model already present, skipping install.');
      }

      // Sanity check: bail early with a clear message if install failed.
      if (!modelFile.existsSync()) {
        throw Exception('Model installation failed — file missing at: $modelPath');
      }

      // Register the model file with flutter_gemma. This call is idempotent:
      // if it is already set as the active model it is a no-op.
      await FlutterGemma.installModel(modelType: ModelType.gemmaIt)
          .fromFile(modelPath)
          .install();

      final model = await FlutterGemma.getActiveModel();
      if (model == null) {
        throw Exception('flutter_gemma returned null after successful install.');
      }

      await _setupChat(model);
    } catch (e) {
      debugPrint('LLM Init Error: $e');
      if (_llmInitRetries == 0) {
        _llmInitRetries++;
        debugPrint('Neuraline: Retrying LLM init in 3 seconds...');
        Future.delayed(const Duration(seconds: 3), _initializeLLM);
      } else {
        debugPrint('Neuraline: LLM init failed after retry. Chat will use fallback.');
      }
    }
  }

  /// Installs the model file to [destPath].
  /// Tries bundled assets first; falls back to network download.
  Future<void> _installModel(String destPath) async {
    // Ensure the parent directory exists.
    await File(destPath).parent.create(recursive: true);

    // Attempt 1: extract from bundled assets (fast, offline).
    try {
      debugPrint('LLM: Attempting asset install...');
      final ByteData data = await rootBundle
          .load('assets/models/${LLMConfig.modelFileName}');
      final Uint8List bytes =
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
      await File(destPath).writeAsBytes(bytes, flush: true);
      debugPrint('LLM: Asset install succeeded → $destPath');
      return;
    } catch (e) {
      debugPrint('LLM: Asset install failed ($e), falling back to network...');
    }

    // Attempt 2: network download via flutter_gemma.
    // The plugin writes the file to its own managed location; afterwards we
    // verify the registered active model's path matches what we expect.
    try {
      debugPrint('LLM: Starting network download...');
      await FlutterGemma.installModel(modelType: ModelType.gemmaIt)
          .fromNetwork(LLMConfig.downloadUrl)
          .withProgress((progress) => debugPrint('LLM Download: $progress%'))
          .install();
      debugPrint('LLM: Network download completed.');
    } catch (e) {
      debugPrint('LLM: Network install failed: $e');
      rethrow;
    }
  }

  Future<void> _setupChat(InferenceModel model) async {
    try {
      // Gemma 4 E2B supports: thinking ✅  function calling ✅  vision ✅
      // Vision and audio are disabled here because the desktop engine is
      // currently initialised without those backends (enableVision: false,
      // enableAudio: false in flutter_gemma's LiteRT init). Enable them in
      // the engine config first, then flip these flags to true.
      _llmChat = await model.createChat(
        isThinking: true,
        temperature: 0.8,
        supportsFunctionCalls: true,
        supportImage: false,
        supportAudio: false,
      );
      await _llmChat!.addQueryChunk(
        Message.systemInfo(text: LLMConfig.systemInstruction),
      );
      _llmReady = true;
      debugPrint('LLM: Neuraline Governor personality loaded.');
    } catch (e) {
      debugPrint('LLM Setup Error: $e');
    }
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
        ? const [
            NeuralineChatMessage(
              role: 'assistant',
              text:
                  'Neuraline Core is awake. Whisper a task, a note idea, or a memory to search.',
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

  Future<void> sendChatMessage(String input) async {
    final s = _active;
    final trimmed = input.trim();
    if (s == null || trimmed.isEmpty) return;

    final withUserMessage = [
      ...s.chatMessages,
      NeuralineChatMessage(role: 'user', text: trimmed),
    ];

    emit(
      s.copyWith(
        showChat: true,
        showEditor: false,
        chatMessages: withUserMessage,
      ),
    );
    _setCoreBehavior('neural_fire', intensity: 1.15);

    if (!_llmReady || _llmChat == null) {
      final fallback = _buildCoreReply(
        input: trimmed,
        workflowOverride: s.workflowOverride,
        actionIntent: null,
      );
      emit(
        _active!.copyWith(
          chatMessages: [
            ..._active!.chatMessages,
            NeuralineChatMessage(role: 'assistant', text: fallback),
          ],
        ),
      );
      return;
    }

    try {
      await _llmChat!.addQueryChunk(Message.text(text: trimmed, isUser: true));
      final response = await _llmChat!.generateChatResponse();

      final responseText = response is TextResponse
          ? response.token
          : response.toString();

      try {
        final Map<String, dynamic> data = jsonDecode(responseText);
        final String message = data['message'] ?? '...';
        final interventions = data['interventions'] as List?;

        emit(
          _active!.copyWith(
            chatMessages: [
              ..._active!.chatMessages,
              NeuralineChatMessage(role: 'assistant', text: message),
            ],
          ),
        );

        if (interventions != null) {
          for (final item in interventions) {
            _handleAgenticIntervention(item as Map<String, dynamic>);
          }
        }
      } catch (_) {
        // Model returned non-JSON — surface it as-is.
        emit(
          _active!.copyWith(
            chatMessages: [
              ..._active!.chatMessages,
              NeuralineChatMessage(role: 'assistant', text: responseText),
            ],
          ),
        );
      }
    } catch (e) {
      debugPrint('LLM Chat Error: $e');
    }

    await Future.delayed(const Duration(milliseconds: 250));
    _setCoreBehavior('neural_drift');
  }

  void _handleAgenticIntervention(Map<String, dynamic> item) {
    final action = item['action'] as String?;
    final nodeIdRaw = item['node_id'];
    final intensity = (item['intensity'] as num?)?.toDouble() ?? 1.0;

    switch (action) {
      case 'isolate_node':
        if (nodeIdRaw != null) {
          final id = int.tryParse(nodeIdRaw.toString());
          if (id != null) selectNode(id);
        }
      case 'set_visual_state':
        final state = item['state'] as String? ?? 'active';
        _setCoreBehavior(state, intensity: intensity);
      case 'link_nodes':
        debugPrint(
          'LLM Intervention: linking nodes ${item['source_id']} -> ${item['target_id']}',
        );
    }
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

  void saveNote({String? title, String? contentJson}) {
    final s = _active;
    if (s == null || s.activeNoteId == null) return;

    final note = _repository.getNote(s.activeNoteId!);
    if (note == null) return;

    if (title != null) note.title = title;
    if (contentJson != null) note.contentJson = contentJson;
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
    _repository.updateNoteContent(s.activeNoteId!, contentJson);
    emit(s.copyWith(activeNoteContent: contentJson));
  }

  // ── LLM / AI traversal ─────────────────────────────────────────────────────

  Future<void> aiSearchTraverse(String userQuery) async {
    final s = _active;
    if (s == null || s.isTraversing) return;

    _setCoreBehavior('traversing', intensity: 1.1);
    emit(
      s.copyWith(
        isTraversing: true,
        coreBehavior: 'traversing',
        coreBehaviorIntensity: 1.1,
      ),
    );

    // TODO: replace with real findSimilarNotes() call
    final neuralPath = <int>[10, 42, 7];
    _js('window.neuraline.setTraversed(${jsonEncode(neuralPath)})');

    await Future.delayed(const Duration(seconds: 4));

    _setCoreBehavior('neural_drift');
    _js('window.neuraline.focusNode("${neuralPath.last}")');
    _js('window.neuraline.setTraversed([])');

    final current = _active;
    if (current == null) return;

    emit(
      current.copyWith(
        isTraversing: false,
        selectedNodeId: neuralPath.last,
        showEditor: true,
        coreBehavior: 'neural_drift',
        coreBehaviorIntensity: 1.0,
      ),
    );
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
    required String? actionIntent,
  }) {
    final workflowText = workflowOverride.trim();
    final overrideLead = workflowText.isEmpty
        ? ''
        : 'Workflow override active: "$workflowText". ';

    if (actionIntent != null) {
      return '${overrideLead}I detected an agentic intent for `$actionIntent`. MediaPipe tool execution is not wired yet, but this chat panel and the Three.js core-state bridge are ready for that next step.';
    }

    return '${overrideLead}I heard: "$input". The core chat panel is now wired into Neuraline, and this is where local MediaPipe streaming plus ObjectBox-backed actions will surface next.';
  }

  void _js(String script) {
    debugPrint(
      '_js: ${script.length > 80 ? "${script.substring(0, 80)}…" : script}',
    );
    sphereKey.currentState?.executeScript(script);
  }
}
