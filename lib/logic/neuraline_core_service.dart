import 'package:neuraline/logic/neuraline_runtime.dart';
import 'package:neuraline/logic/neuraline_llamadart_runtime.dart';

class NeuralineCoreService {
  final _llamadartRuntime = NeuralineLlamadartRuntime.instance;
  NeuralineRuntime? _activeRuntime;

  Future<String> Function(String fn, Map<String, dynamic> args)? onToolCall;

  NeuralineRuntime? get activeRuntime => _activeRuntime;

  Future<NeuralineCoreSnapshot> bootstrap({
    void Function(NeuralineCoreSnapshot snapshot)? onProgress,
  }) async {
    final snapshot = await _llamadartRuntime.bootstrap(onProgress: onProgress);

    if (snapshot.isReady) {
      _activeRuntime = _llamadartRuntime;
      _llamadartRuntime.setToolHandler((fn, args) async {
        if (onToolCall != null) {
          return await onToolCall!(fn, args);
        }
        return 'Tool handler not configured';
      });
    }

    return snapshot;
  }

  Future<NeuralineCoreSnapshot> downloadModel({
    void Function(NeuralineCoreSnapshot snapshot)? onProgress,
  }) async {
    return _llamadartRuntime.downloadModel(onProgress: onProgress);
  }

  Stream<NeuralineCoreChunk> generateResponse(
    String prompt, {
    List<Map<String, String>> history = const [],
  }) {
    return _llamadartRuntime.generateResponse(prompt, history: history);
  }

  Future<void> dispose() async {
    await _llamadartRuntime.dispose();
  }
}