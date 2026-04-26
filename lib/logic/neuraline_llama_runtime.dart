import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:neuraline/logic/llm_config.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:neuraline/logic/neuraline_runtime.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class NeuralineLlamaRuntime implements NeuralineRuntime {
  NeuralineLlamaRuntime._internal();
  static final NeuralineLlamaRuntime instance = NeuralineLlamaRuntime._internal();
  Process? _serverProcess;
  final HttpClient _httpClient = HttpClient();
  bool _disposed = false;
  Uri? _serverUri;
  final _statusController = StreamController<NeuralineCoreSnapshot>.broadcast();
  static final _globalStatusController = StreamController<NeuralineCoreSnapshot>.broadcast();

  @override
  NeuralineRuntimeKind get kind => NeuralineRuntimeKind.localSidecar;

  @override
  String get name => 'Local Llama.cpp CLI Runtime';

  @override
  bool get supportsManagedDownload => true;

  Future<Directory> _coreDirectory() async {
    final base = await getApplicationSupportDirectory();
    final dir = Directory(p.join(base.path, 'neuraline_core'));
    await dir.create(recursive: true);
    return dir;
  }

  Future<File> _modelFile() async {
    final dir = await _coreDirectory();
    return File(p.join(dir.path, LLMConfig.modelFileName));
  }

  Future<File?> _findExistingModel() async {
    final dir = await _coreDirectory();
    final candidates = [
      File(p.join(dir.path, LLMConfig.modelFileName)),
      File(p.join(dir.path, 'Qwen3-0.6B.litertlm')),
      File(p.join(dir.path, 'gemma-4-E2B-it.litertlm')),
      File(p.join(dir.path, 'qwen3-0.6b-q4_k_m.gguf')),
      File(p.join(dir.path, 'Qwen3-0.6B-Q4_K_M.gguf')),
      File(p.join(dir.path, 'gemma-4-E2B-it-GGUF-UD-Q6_K_XL.gguf')),
      File(p.join(dir.path, 'gemma-4-E2B-it-UD-Q6_K_XL.gguf')),
    ];
      for (final file in candidates) {
        if (await file.exists()) {
          // If a model file exists, prefer it regardless of size to allow
          // on-disk presence to short-circuit downloads. Validation will
          // still occur later when attempting to load/start the server.
          return file;
        }
      }
      return null;
    }

  Future<File> _manifestFile() async {
    final dir = await _coreDirectory();
    return File(p.join(dir.path, LLMConfig.manifestFileName));
  }

  @override
  Stream<NeuralineCoreSnapshot> get statusStream => _statusController.stream;
  static Stream<NeuralineCoreSnapshot> get globalStatusStream => _globalStatusController.stream;

  Future<NeuralineCoreSnapshot> bootstrap({
    void Function(NeuralineCoreSnapshot snapshot)? onProgress,
  }) async {
    if (_disposed) {
      return NeuralineCoreSnapshot(
        status: NeuralineCoreStatus.error,
        message: 'Runtime has been disposed.',
        runtimeKind: kind,
        runtimeName: name,
      );
    }

    try {
      final modelFile = await _modelFile();
      File? model = modelFile;

      if (!await _isValidModel(modelFile)) {
        model = await _findExistingModel();
      }

    if (model == null) {
      // Do not auto-download on startup. Expose a downloadRequired signal for user action.
      final notFoundSnap = NeuralineCoreSnapshot(
        status: NeuralineCoreStatus.downloadRequired,
        message:
            '${LLMConfig.modelDisplayName} not found. Tap "Initialize Core" to download and start. (path: ${modelFile.path})',
        runtimeKind: kind,
        runtimeName: name,
        modelPath: modelFile.path,
      );
      _statusController.add(notFoundSnap);
      onProgress?.call(notFoundSnap);
      return notFoundSnap;
    }

    final snap = NeuralineCoreSnapshot(
      status: NeuralineCoreStatus.checking,
      message:
          'Initializing core for ${LLMConfig.modelDisplayName} (path: ${model.path})',
      runtimeKind: kind,
      runtimeName: name,
      modelPath: model.path,
    );
    _statusController.add(snap);
    _globalStatusController.add(snap);
    onProgress?.call(snap);

    // If we have an existing model, announce and use it without re-downloading
    if (model != null) {
      final usingSnap = NeuralineCoreSnapshot(
        status: NeuralineCoreStatus.ready,
        message: 'Using existing model at ${model.path}',
        runtimeKind: kind,
        runtimeName: name,
        modelPath: model.path,
      );
      _statusController.add(usingSnap);
      _globalStatusController.add(usingSnap);
      onProgress?.call(usingSnap);
    }

    await _startLlamaServer(model.path, onProgress: onProgress);
    await _writeManifest(model.path);

    final readySnap = NeuralineCoreSnapshot(
      status: NeuralineCoreStatus.ready,
      message: '${LLMConfig.modelDisplayName} loaded and ready.',
      runtimeKind: kind,
      runtimeName: name,
      modelPath: model.path,
    );
    _statusController.add(readySnap);
    _globalStatusController.add(readySnap);
    onProgress?.call(readySnap);

    return readySnap;
    } catch (e) {
      final errorSnap = NeuralineCoreSnapshot(
        status: NeuralineCoreStatus.error,
        message: 'Llama runtime bootstrap failed: $e',
        runtimeKind: kind,
        runtimeName: name,
      );
      _statusController.add(errorSnap);
      _globalStatusController.add(errorSnap);
      return errorSnap;
    }
  }

  @override
  Future<NeuralineCoreSnapshot> downloadModel({
    void Function(NeuralineCoreSnapshot snapshot)? onProgress,
  }) async {
    final modelFile = await _modelFile();
    final tempFile = File('${modelFile.path}.part');
    final httpClient = HttpClient();
    File? finalModelFile;

    try {
      onProgress?.call(
        NeuralineCoreSnapshot(
          status: NeuralineCoreStatus.downloading,
          message: 'Downloading ${LLMConfig.modelDisplayName}...',
          progress: 0,
          runtimeKind: kind,
          runtimeName: name,
          modelPath: modelFile.path,
        ),
      );

      // Allow overriding the download URL via environment variable for GGUF file
      final envUrl = Platform.environment['NEURALINE_GGUF_URL']?.trim();
      final urlToDownload = (envUrl != null && envUrl.isNotEmpty)
          ? envUrl
          : LLMConfig.downloadUrl;
      if (urlToDownload == null || urlToDownload.isEmpty) {
        throw StateError('No GGUF download URL configured. Set NEURALINE_GGUF_URL or LLMConfig.downloadUrl.');
      }
      // Determine final filename from URL (to support various model file names)
      final String finalName = Uri.parse(urlToDownload).pathSegments.isNotEmpty
          ? Uri.parse(urlToDownload).pathSegments.last
          : LLMConfig.modelFileName;
      finalModelFile = File(p.join(modelFile.parent.path, finalName));
      final request = await httpClient.getUrl(Uri.parse(urlToDownload));
      final response = await request.close();
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException(
          'Unexpected status ${response.statusCode}',
          uri: Uri.parse(LLMConfig.downloadUrl),
        );
      }

      if (await tempFile.exists()) {
        await tempFile.delete();
      }

      final sink = tempFile.openWrite();
      final totalBytes = response.contentLength;
      var receivedBytes = 0;

      await for (final chunk in response) {
        sink.add(chunk);
        receivedBytes += chunk.length;

        if (totalBytes > 0) {
          onProgress?.call(
            NeuralineCoreSnapshot(
              status: NeuralineCoreStatus.downloading,
              message: 'Downloading ${LLMConfig.modelDisplayName}...',
              progress: receivedBytes / totalBytes,
              runtimeKind: kind,
              runtimeName: name,
              modelPath: finalModelFile.path,
            ),
          );
        }
      }

      await sink.flush();
      await sink.close();

      // Move to final file name if needed
      if (await finalModelFile.exists()) {
        await finalModelFile.delete();
      }
      await tempFile.rename(finalModelFile.path);

      if (!await _isValidModel(finalModelFile!)) {
        throw const FileSystemException('Downloaded model failed validation.');
      }

      onProgress?.call(
        NeuralineCoreSnapshot(
          status: NeuralineCoreStatus.checking,
          message: 'Starting server with ${LLMConfig.modelDisplayName}...',
          progress: 1,
          runtimeKind: kind,
          runtimeName: name,
          modelPath: finalModelFile!.path,
        ),
      );

      await _startLlamaServer(finalModelFile!.path, onProgress: onProgress);
      await _writeManifest(finalModelFile!.path);

      return NeuralineCoreSnapshot(
        status: NeuralineCoreStatus.ready,
        message: '${LLMConfig.modelDisplayName} loaded and ready.',
        progress: 1,
        runtimeKind: kind,
        runtimeName: name,
        modelPath: finalModelFile!.path,
      );
    } catch (e) {
      if (await tempFile.exists()) {
        try { await tempFile.delete(); } catch (_) {}
      }
      final failedPath = finalModelFile?.path;
      final failedSize = finalModelFile != null ? (await finalModelFile!.length()) : 0;
      return NeuralineCoreSnapshot(
        status: NeuralineCoreStatus.error,
        message: 'Model download failed: $e (path: $failedPath, size: $failedSize, min: ${LLMConfig.minimumModelBytes})',
        runtimeKind: kind,
        runtimeName: name,
      );
    } finally {
      httpClient.close(force: true);
    }
  }

  @override
  Stream<NeuralineCoreChunk> generateResponse(String prompt, {List<Map<String, String>> history = const []}) async* {
    // Try REST-based streaming from llama-server; if 400/bad request, fall back to alternative payloads
    // Port override for flexibility on different systems
    final port = int.tryParse(Platform.environment['NEURALINE_LLAMA_PORT'] ?? '8080') ?? 8080;
    final url = Uri.parse('http://127.0.0.1:${port}/v1/chat/completions');
    print('[Neuraline] Chat endpoint: $url');
    final httpClient = HttpClient();
    final payload = {
      'messages': [
        {'role': 'system', 'content': LLMConfig.systemInstruction.trim()},
        ...history,
        {'role': 'user', 'content': prompt}
      ],
      'stream': true
    };

    // Send once with full history
    try {
        final req = await httpClient.postUrl(url);
        req.headers.set('Content-Type', 'application/json');
        req.add(utf8.encode(jsonEncode(payload)));
        final resp = await req.close();
        if (resp.statusCode != 200) {
          final errorBody = await resp.transform(utf8.decoder).join();
          yield NeuralineCoreChunk.text('Error: Unable to obtain response from server (HTTP ${resp.statusCode}). Details: $errorBody');
          return;
        }
        await for (final line in resp.transform(utf8.decoder).transform(const LineSplitter())) {
          final trimmed = line.trim();
          if (trimmed.isEmpty) continue;
          if (trimmed.startsWith('data: ')) {
            final data = trimmed.substring(6);
            if (kDebugMode) print('[NeuralineDebug] raw data: $data');
            if (data == '[DONE]') break;
            try {
              final jsonLine = jsonDecode(data) as Map<String, dynamic>;
              final choices = jsonLine['choices'];
              if (choices is List && choices.isNotEmpty) {
                final delta = choices[0]['delta'];
                if (delta != null) {
                  if (delta['reasoning_content'] != null) {
                    final thinking = delta['reasoning_content'].toString();
                    if (thinking.isNotEmpty) {
                      yield NeuralineCoreChunk.thinking(thinking);
                    }
                  }
                  if (delta['content'] != null) {
                    var content = delta['content'].toString();
                    // Remove leaked think tags from content (e.g., <think>...<\/think>)
                    content = content.replaceAll(RegExp(r'<think>.*?</think>', dotAll: true), '');
                    if (content.isNotEmpty) {
                      yield NeuralineCoreChunk.text(content);
                    }
                  }
                }
              }
            } catch (_) {
              // not JSON, render as-is
              yield NeuralineCoreChunk.text(trimmed);
            }
          } else {
            // Non-data line - ignore (not a data payload)
            continue;
          }
        }
        return; // completed successfully
      } catch (e) {
        yield NeuralineCoreChunk.text('Error: Unable to obtain response from server ($e).');
        return;
      }
  }

  String? _extractContentFromLine(String line) {
    var s = line.trim();
    if (s.startsWith('data:')) {
      s = s.substring(5).trim();
    }
    if (s.isEmpty) return null;
    try {
      final json = jsonDecode(s);
      if (json is Map) {
        final choices = json['choices'];
        if (choices is List && choices.isNotEmpty) {
          final delta = choices[0]['delta'];
          if (delta != null) {
            if (delta['content'] != null) {
              final content = delta['content'];
              return content.toString();
            }
          }
        }
        if (choices is List && choices.isNotEmpty && choices[0]['message'] != null) {
          final content = choices[0]['message']['content'];
          return content?.toString();
        }
      }
    } catch (_) {
      // not JSON, fallback
    }
    return s;
  }

  String _stripMarkdown(String text) {
    var t = text;
    // Remove bold and italics markers
    t = t.replaceAll(RegExp(r'\*\*(.*?)\*\*', dotAll: true), r'$1');
    t = t.replaceAll(RegExp(r'\*(.*?)\*', dotAll: true), r'$1');
    // Remove inline code
    t = t.replaceAll(RegExp(r'`([^`]+)`'), r'$1');
    // Remove markdown headings
    t = t.replaceAll(RegExp(r'(?m)^#{1,6}\s+(.*)$'), r'$1');
    // Normalize list markers
    t = t.replaceAll(RegExp(r'(?m)^\s*[-*]\s+'), '• ');
    return t.trim();
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    _serverProcess?.kill();
    _serverProcess = null;
    _serverUri = null;
    _httpClient.close(force: true);
    await _globalStatusController.close();
    await _statusController.close();
  }

  Future<void> _startLlamaServer(
    String modelPath, {
    void Function(NeuralineCoreSnapshot snapshot)? onProgress,
  }) async {
    _serverProcess?.kill();
    _serverProcess = null;

    // Look next to the executable (works in both dev and production)
    String exeDir = Directory(Platform.resolvedExecutable).parent.path;
    String cliExe = p.join(exeDir, 'llama-server.exe');
    final altCliExe = p.join(exeDir, 'llama-cli.exe');

    // Fallback: look in build/windows/x64/runner/Debug (for development)
    if (!await File(cliExe).exists() && !await File(altCliExe).exists()) {
      final devDir = p.join(Directory.current.path, 'build', 'windows', 'x64', 'runner', 'Debug');
      if (await Directory(devDir).exists()) {
        cliExe = p.join(devDir, 'llama-server.exe');
      }
    }

    String actualCli;
    if (await File(cliExe).exists()) {
      actualCli = cliExe;
    } else if (await File(altCliExe).exists()) {
      actualCli = altCliExe;
      exeDir = Directory(altCliExe).parent.path;
    } else {
      throw Exception('llama-server.exe not found. Searched: $cliExe, $altCliExe');
    }

    final nativePath = Platform.isWindows
        ? modelPath.replaceAll('/', r'\')
        : modelPath;

    final numThreads = Platform.numberOfProcessors.clamp(1, 8);

    onProgress?.call(
      NeuralineCoreSnapshot(
        status: NeuralineCoreStatus.checking,
        message: 'Loading model...',
        progress: 0.2,
        runtimeKind: kind,
        runtimeName: name,
        modelPath: modelPath,
      ),
    );

    _serverProcess = await Process.start(
      actualCli,
      [
        '-m', nativePath, 
        '-c', LLMConfig.nCtx.toString(), 
        '-t', numThreads.toString(), 
        '--port', '8080',
        // Enforce CPU-only mode to prevent GPU memory starvation
        // which crashes the WebGL neural map
        '-ngl', '0'
      ],
      workingDirectory: exeDir,
    );

    _serverProcess!.stderr
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen((line) {
      print('[llama] $line');
    });

    // Wait for server to be ready by polling
    for (int i = 0; i < 60; i++) {
      try {
        final checkClient = HttpClient();
        final check = await checkClient.getUrl(Uri.parse('http://127.0.0.1:8080/v1/models')).timeout(const Duration(seconds: 2));
        await check.close();
        checkClient.close();
        break; // Ready!
      } catch (e) {
        await Future.delayed(const Duration(seconds: 1));
      }
    }

    onProgress?.call(
      NeuralineCoreSnapshot(
        status: NeuralineCoreStatus.ready,
        message: 'Server ready.',
        progress: 1,
        runtimeKind: kind,
        runtimeName: name,
        modelPath: modelPath,
      ),
    );
  }

  Future<bool> _isValidModel(File modelFile) async {
    if (!await modelFile.exists()) return false;
    final size = await modelFile.length();
    return size >= LLMConfig.minimumModelBytes;
  }

  Future<void> _writeManifest(String modelPath) async {
    final manifest = await _manifestFile();
    final payload = {
      'modelId': LLMConfig.modelId,
      'displayName': LLMConfig.modelDisplayName,
      'fileName': LLMConfig.modelFileName,
      'downloadUrl': LLMConfig.downloadUrl,
      'modelPath': modelPath,
      'runtimeKind': kind.name,
      'runtimeName': name,
      'provider': 'Neuraline',
      'updatedAt': DateTime.now().toIso8601String(),
      'minimumModelBytes': LLMConfig.minimumModelBytes,
    };
    await manifest.writeAsString(jsonEncode(payload));
  }
}
