import 'package:neuraline/logic/neuraline_llama_runtime.dart';
import 'package:neuraline/logic/neuraline_runtime.dart';
import 'package:neuraline/logic/neuraline_sidecar_runtime.dart';

class NeuralineCoreService {
  late final NeuralineRuntime _llamaRuntime = NeuralineLlamaRuntime.instance;
  late final NeuralineRuntime _sidecarRuntime = NeuralineSidecarRuntime();

  NeuralineRuntime? _activeRuntime;
  NeuralineRuntime? _managedDownloadRuntime;

  List<NeuralineRuntime> get _runtimeOrder => [_llamaRuntime, _sidecarRuntime];

  Future<NeuralineCoreSnapshot> bootstrap() async {
    _activeRuntime = null;
    _managedDownloadRuntime = null;

    NeuralineCoreSnapshot? firstFailure;

    for (final runtime in _runtimeOrder) {
      final snapshot = await runtime.bootstrap();
      if (snapshot.isReady) {
        _activeRuntime = runtime;
        if (firstFailure == null) return snapshot;
        return NeuralineCoreSnapshot(
          status: snapshot.status,
          message: '${firstFailure.runtimeName} unavailable. ${snapshot.message}',
          progress: snapshot.progress,
          modelPath: snapshot.modelPath,
          runtimeKind: snapshot.runtimeKind,
          runtimeName: snapshot.runtimeName,
        );
      }

      if (runtime.supportsManagedDownload &&
          snapshot.status == NeuralineCoreStatus.downloadRequired) {
        _managedDownloadRuntime = runtime;
        if (firstFailure == null) return snapshot;
        return NeuralineCoreSnapshot(
          status: snapshot.status,
          message: '${firstFailure.runtimeName} unavailable. ${snapshot.message}',
          progress: snapshot.progress,
          modelPath: snapshot.modelPath,
          runtimeKind: snapshot.runtimeKind,
          runtimeName: snapshot.runtimeName,
        );
      }

      firstFailure ??= snapshot;
    }

    return firstFailure ??
        NeuralineCoreSnapshot(
          status: NeuralineCoreStatus.error,
          message: 'No Neuraline runtime is configured.',
          runtimeKind: NeuralineRuntimeKind.localSidecar,
          runtimeName: 'Neuraline Runtime',
        );
  }

  Future<NeuralineCoreSnapshot> downloadModel({
    void Function(NeuralineCoreSnapshot snapshot)? onProgress,
  }) async {
    final runtime = _managedDownloadRuntime ?? _llamaRuntime;
    final snapshot = await runtime.downloadModel(onProgress: onProgress);
    if (snapshot.isReady) {
      _activeRuntime = runtime;
    }
    return snapshot;
  }

  Stream<NeuralineCoreChunk> generateResponse(String prompt, {List<Map<String, String>> history = const []}) {
    final runtime = _activeRuntime;
    if (runtime == null) {
      throw StateError('Neuraline Core is not initialized yet.');
    }
    return runtime.generateResponse(prompt, history: history);
  }

  Future<void> dispose() async {
    await _llamaRuntime.dispose();
    await _sidecarRuntime.dispose();
  }
}
