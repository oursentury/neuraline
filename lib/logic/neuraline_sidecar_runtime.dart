import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:neuraline/logic/llm_config.dart';
import 'package:neuraline/logic/neuraline_runtime.dart';

class NeuralineSidecarRuntime implements NeuralineRuntime {
  final HttpClient _httpClient = HttpClient();

  @override
  NeuralineRuntimeKind get kind => NeuralineRuntimeKind.localSidecar;

  @override
  String get name => 'Local Sidecar Runtime';

  @override
  bool get supportsManagedDownload => false;

  Uri _uri(String path) => Uri.parse('${LLMConfig.sidecarBaseUrl}$path');

  @override
  Future<NeuralineCoreSnapshot> bootstrap({
    void Function(NeuralineCoreSnapshot snapshot)? onProgress,
  }) async {
    onProgress?.call(
      NeuralineCoreSnapshot(
        status: NeuralineCoreStatus.checking,
        message: 'Checking $name...',
        runtimeKind: kind,
        runtimeName: name,
      ),
    );

    try {
      final request = await _httpClient
          .getUrl(_uri('/health'))
          .timeout(LLMConfig.sidecarRequestTimeout);
      request.headers.contentType = ContentType.json;
      final response = await request.close().timeout(
        LLMConfig.sidecarRequestTimeout,
      );
      final body = await response.transform(utf8.decoder).join();

      if (response.statusCode != HttpStatus.ok) {
        return NeuralineCoreSnapshot(
          status: NeuralineCoreStatus.error,
          message:
              '$name responded with HTTP ${response.statusCode}. Start the sidecar service or use the embedded fallback.',
          runtimeKind: kind,
          runtimeName: name,
        );
      }

      final payload = _parseJsonMap(body);
      final ready = payload['ready'] == true ||
          payload['status']?.toString().toLowerCase() == 'ready';
      final statusMessage = payload['message']?.toString().trim();
      final modelPath = payload['modelPath']?.toString();

      if (!ready) {
        return NeuralineCoreSnapshot(
          status: NeuralineCoreStatus.error,
          message: statusMessage?.isNotEmpty == true
              ? statusMessage!
              : '$name is reachable but not ready yet.',
          runtimeKind: kind,
          runtimeName: name,
          modelPath: modelPath,
        );
      }

      return NeuralineCoreSnapshot(
        status: NeuralineCoreStatus.ready,
        message: statusMessage?.isNotEmpty == true
            ? statusMessage!
            : '$name is online and ready.',
        runtimeKind: kind,
        runtimeName: name,
        modelPath: modelPath,
      );
    } on TimeoutException {
      return NeuralineCoreSnapshot(
        status: NeuralineCoreStatus.error,
        message:
            '$name did not respond at ${LLMConfig.sidecarBaseUrl}. Start the local runtime to unlock multimodal Neuraline features.',
        runtimeKind: kind,
        runtimeName: name,
      );
    } on SocketException {
      return NeuralineCoreSnapshot(
        status: NeuralineCoreStatus.error,
        message:
            '$name is not running at ${LLMConfig.sidecarBaseUrl}. Start the local runtime to unlock multimodal Neuraline features.',
        runtimeKind: kind,
        runtimeName: name,
      );
    } catch (e) {
      return NeuralineCoreSnapshot(
        status: NeuralineCoreStatus.error,
        message: '$name bootstrap failed: $e',
        runtimeKind: kind,
        runtimeName: name,
      );
    }
  }

  @override
  Future<NeuralineCoreSnapshot> downloadModel({
    void Function(NeuralineCoreSnapshot snapshot)? onProgress,
  }) async {
    return NeuralineCoreSnapshot(
      status: NeuralineCoreStatus.error,
      message:
          '$name manages models outside Flutter. Start the sidecar service instead of using in-app download.',
      runtimeKind: kind,
      runtimeName: name,
    );
  }

  @override
  Stream<NeuralineCoreChunk> generateResponse(String prompt, {List<Map<String, String>> history = const []}) async* {
    final request = await _httpClient
        .postUrl(_uri('/chat'))
        .timeout(LLMConfig.sidecarRequestTimeout);
    request.headers.contentType = ContentType.json;
    request.write(
      jsonEncode({
        'prompt': prompt,
        'stream': true,
        'systemInstruction': LLMConfig.systemInstruction,
      }),
    );

    final response = await request.close().timeout(
      LLMConfig.sidecarRequestTimeout,
    );

    if (response.statusCode != HttpStatus.ok) {
      final body = await response.transform(utf8.decoder).join();
      throw HttpException(
        '$name chat request failed with HTTP ${response.statusCode}: $body',
        uri: _uri('/chat'),
      );
    }

    await for (final rawLine in response
        .transform(utf8.decoder)
        .transform(const LineSplitter())) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;

      final normalizedLine = line.startsWith('data:')
          ? line.substring(5).trim()
          : line;
      if (normalizedLine.isEmpty || normalizedLine == '[DONE]') {
        continue;
      }

      final payload = _tryParseJsonMap(normalizedLine);
      if (payload == null) {
        yield NeuralineCoreChunk.text(normalizedLine);
        continue;
      }

      final chunkKind =
          payload['kind']?.toString() ??
          payload['type']?.toString() ??
          'text';
      final text =
          payload['text']?.toString() ??
          payload['content']?.toString() ??
          payload['delta']?.toString() ??
          '';

      if (text.isEmpty) continue;
      if (chunkKind == 'thinking') {
        yield NeuralineCoreChunk.thinking(text);
      } else {
        yield NeuralineCoreChunk.text(text);
      }
    }
  }

  @override
  Future<void> dispose() async {
    _httpClient.close(force: true);
  }

  Map<String, dynamic> _parseJsonMap(String source) {
    final dynamic parsed = jsonDecode(source);
    if (parsed is Map<String, dynamic>) return parsed;
    throw const FormatException('Expected a JSON object.');
  }

  Map<String, dynamic>? _tryParseJsonMap(String source) {
    try {
      return _parseJsonMap(source);
    } catch (_) {
      return null;
    }
  }
}
