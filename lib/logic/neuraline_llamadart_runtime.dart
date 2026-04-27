import 'dart:async';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:llamadart/llamadart.dart';
import 'package:path_provider/path_provider.dart';
import 'package:neuraline/logic/llm_config.dart';
import 'package:neuraline/logic/neuraline_runtime.dart';

class NeuralineLlamadartRuntime implements NeuralineRuntime {
  static final NeuralineLlamadartRuntime instance = NeuralineLlamadartRuntime._();
  NeuralineLlamadartRuntime._();

  LlamaEngine? _engine;
  ChatSession? _session;
  bool _disposed = false;
  Future<String> Function(String fn, Map<String, dynamic> args)? _toolHandler;
  final _statusController = StreamController<NeuralineCoreSnapshot>.broadcast();

  static Stream<NeuralineCoreSnapshot> get globalStatusStream => instance._statusController.stream;

  void setToolHandler(Future<String> Function(String fn, Map<String, dynamic> args) handler) {
    _toolHandler = handler;
  }

  Future<String> _getModelDirectory() async {
    // Windows: C:\Users\<user>\AppData\Roaming\com.seiza\neuraline_core
    final supportDir = await getApplicationSupportDirectory();
    final modelDir = Directory('${supportDir.path}/neuraline/core');
    if (!await modelDir.exists()) {
      await modelDir.create(recursive: true);
    }
    return modelDir.path;
  }

  Future<String> _getFullModelPath() async {
    final modelDir = await _getModelDirectory();
    return '$modelDir/${LLMConfig.modelFileName}';
  }

  @override
  NeuralineRuntimeKind get kind => NeuralineRuntimeKind.embeddedFlutterGemma;

  @override
  String get name => 'Llama Dart Runtime';

  @override
  bool get supportsManagedDownload => false;

  @override
  Future<NeuralineCoreSnapshot> bootstrap({
    void Function(NeuralineCoreSnapshot snapshot)? onProgress,
  }) async {
    if (_disposed) {
      final snap = NeuralineCoreSnapshot(
        status: NeuralineCoreStatus.error,
        message: 'Runtime has been disposed.',
        runtimeKind: kind,
        runtimeName: name,
      );
      _statusController.add(snap);
      return snap;
    }

    try {
      final checkingSnap = NeuralineCoreSnapshot(
        status: NeuralineCoreStatus.checking,
        message: 'Loading ${LLMConfig.modelDisplayName}...',
        runtimeKind: kind,
        runtimeName: name,
      );
      _statusController.add(checkingSnap);
      onProgress?.call(checkingSnap);

      _engine = LlamaEngine(LlamaBackend());

      final fullModelPath = await _getFullModelPath();
      final modelFile = File(fullModelPath);

      if (await modelFile.exists()) {
        onProgress?.call(NeuralineCoreSnapshot(
          status: NeuralineCoreStatus.checking,
          message: 'Loading model from cache...',
          runtimeKind: kind,
          runtimeName: name,
        ));
        await _engine!.loadModel(fullModelPath);
      } else {
        onProgress?.call(NeuralineCoreSnapshot(
          status: NeuralineCoreStatus.downloading,
          message: 'Downloading ${LLMConfig.modelDisplayName}...',
          runtimeKind: kind,
          runtimeName: name,
        ));
        await _engine!.loadModelFromUrl(LLMConfig.downloadUrl);
      }

      final modelDir = await _getModelDirectory();
      final mmprojPath = '$modelDir/mmproj-F16.gguf';
      final mmprojFile = File(mmprojPath);
      try {
        if (await mmprojFile.exists()) {
          await _engine!.loadMultimodalProjector(mmprojPath);
        }
      } catch (_) {
        // No multimodal projector - continue with text-only mode
      }

      _session = ChatSession(
        _engine!,
        systemPrompt: LLMConfig.systemInstruction,
      );

      final readySnap = NeuralineCoreSnapshot(
        status: NeuralineCoreStatus.ready,
        message: '${LLMConfig.modelDisplayName} loaded and ready.',
        runtimeKind: kind,
        runtimeName: name,
      );

      _statusController.add(readySnap);
      onProgress?.call(readySnap);
      return readySnap;
    } catch (e) {
      final errorSnap = NeuralineCoreSnapshot(
        status: NeuralineCoreStatus.error,
        message: 'Failed to load model: $e',
        runtimeKind: kind,
        runtimeName: name,
      );
      _statusController.add(errorSnap);
      onProgress?.call(errorSnap);
      return errorSnap;
    }
  }

  @override
  Future<NeuralineCoreSnapshot> downloadModel({
    void Function(NeuralineCoreSnapshot snapshot)? onProgress,
  }) async {
    final modelDir = await _getModelDirectory();
    final mmprojPath = '$modelDir/mmproj-F16.gguf';

    onProgress?.call(NeuralineCoreSnapshot(
      status: NeuralineCoreStatus.downloading,
      message: 'Downloading mmproj...',
      runtimeKind: kind,
      runtimeName: name,
    ));

    await _downloadWithHttp(LLMConfig.mmprojUrl, mmprojPath, onProgress: (progress) {
      onProgress?.call(NeuralineCoreSnapshot(
        status: NeuralineCoreStatus.downloading,
        message: 'Downloading mmproj: ${(progress * 100).toInt()}%',
        runtimeKind: kind,
        runtimeName: name,
        progress: progress,
      ));
    });

    return bootstrap(onProgress: onProgress);
  }

  Future<void> _downloadWithHttp(
    String url,
    String destPath, {
    void Function(double progress)? onProgress,
  }) async {
    final client = http.Client();
    final req = http.Request('GET', Uri.parse(url));
    final response = await client.send(req);

    final totalBytes = response.contentLength ?? 0;
    final file = File(destPath);
    final sink = file.openWrite();

    int receivedBytes = 0;
    await for (final chunk in response.stream) {
      sink.add(chunk);
      receivedBytes += chunk.length;
      if (totalBytes > 0 && onProgress != null) {
        onProgress(receivedBytes / totalBytes);
      }
    }

    await sink.close();
    client.close();
  }

  @override
  Stream<NeuralineCoreChunk> generateResponse(
    String prompt, {
    List<Map<String, String>> history = const [],
  }) async* {
    if (_engine == null || _session == null) {
      throw StateError('Engine not initialized');
    }

    final tools = _buildTools();

    try {
      await for (final chunk in _session!.create(
        [LlamaTextContent(prompt)],
        tools: tools,
        enableThinking: true,
      )) {
        final choice = chunk.choices.first;
        final delta = choice.delta;

        if (delta.content != null && delta.content!.isNotEmpty) {
          yield NeuralineCoreChunk.text(delta.content!);
        }

        if (delta.thinking != null && delta.thinking!.isNotEmpty) {
          yield NeuralineCoreChunk.thinking(delta.thinking!);
        }

        if (delta.toolCalls != null) {
          for (final call in delta.toolCalls!) {
            final fnName = call.function?.name ?? '';
            final args = call.function?.arguments ?? '{}';

            if (fnName.isNotEmpty) {
              yield NeuralineCoreChunk.text(
                '<neura:call>{"fn":"$fnName","args":$args}</neura:call>',
              );
            }
          }
        }
      }
    } catch (e) {
      yield NeuralineCoreChunk.text('Error: $e');
    }
  }

  List<ToolDefinition> _buildTools() {
    return [
      ToolDefinition(
        name: 'create_note',
        description: 'Create a new note in the knowledge graph',
        parameters: [
          ToolParam.string('title', description: 'The title of the note', required: true),
        ],
        handler: (params) async {
          final title = params.getRequiredString('title');
          if (_toolHandler != null) {
            return await _toolHandler!('create_note', {'title': title});
          }
          return 'Created note: $title';
        },
      ),
      ToolDefinition(
        name: 'save_note',
        description: 'Update the content of a note',
        parameters: [
          ToolParam.string('content', description: 'The note content (plain text or AppFlowy JSON)', required: true),
          ToolParam.string('title', description: 'New title (optional)'),
          ToolParam.number('id', description: 'Note ID (optional, uses currently selected note if not provided)'),
        ],
        handler: (params) async {
          final content = params.getRequiredString('content');
          final title = params.getString('title');
          final id = params.getInt('id');
          final args = <String, dynamic>{'content': content};
          if (title != null) args['title'] = title;
          if (id != null) args['id'] = id;
          if (_toolHandler != null) {
            return await _toolHandler!('save_note', args);
          }
          return 'Note updated with content ($content)';
        },
      ),
      ToolDefinition(
        name: 'search_notes',
        description: 'Search through the user notes',
        parameters: [
          ToolParam.string('query', description: 'Search query', required: true),
        ],
        handler: (params) async {
          final query = params.getRequiredString('query');
          if (_toolHandler != null) {
            return await _toolHandler!('search_notes', {'query': query});
          }
          return 'Search results for: $query';
        },
      ),
      ToolDefinition(
        name: 'read_note',
        description: 'Read the full content of a note by ID',
        parameters: [
          ToolParam.number('id', description: 'Note ID', required: true),
        ],
        handler: (params) async {
          final id = params.getRequiredInt('id');
          if (_toolHandler != null) {
            return await _toolHandler!('read_note', {'id': id});
          }
          return 'Read note #$id';
        },
      ),
      ToolDefinition(
        name: 'focus_node',
        description: 'Open and focus a specific note by ID',
        parameters: [
          ToolParam.number('id', description: 'Note ID', required: true),
        ],
        handler: (params) async {
          final id = params.getRequiredInt('id');
          if (_toolHandler != null) {
            return await _toolHandler!('focus_node', {'id': id});
          }
          return 'Focused note #$id';
        },
      ),
      ToolDefinition(
        name: 'trash_note',
        description: 'Move a note to trash',
        parameters: [
          ToolParam.number('id', description: 'Note ID', required: true),
        ],
        handler: (params) async {
          final id = params.getRequiredInt('id');
          if (_toolHandler != null) {
            return await _toolHandler!('trash_note', {'id': id});
          }
          return 'Moved note #$id to trash';
        },
      ),
      ToolDefinition(
        name: 'web_search',
        description: 'Search the web for information',
        parameters: [
          ToolParam.string('query', description: 'Search query', required: true),
        ],
        handler: (params) async {
          final query = params.getRequiredString('query');
          if (_toolHandler != null) {
            return await _toolHandler!('web_search', {'query': query});
          }
          return 'Web search results for: $query';
        },
      ),
    ];
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    await _statusController.close();
    await _engine?.dispose();
    _engine = null;
    _session = null;
  }
}
