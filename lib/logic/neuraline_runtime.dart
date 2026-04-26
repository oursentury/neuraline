enum NeuralineCoreStatus {
  checking,
  downloadRequired,
  downloading,
  ready,
  error,
}

enum NeuralineRuntimeKind {
  localSidecar,
  embeddedFlutterGemma,
  cloud,
}

enum NeuralineCoreChunkKind {
  text,
  thinking,
}

class NeuralineCoreChunk {
  final NeuralineCoreChunkKind kind;
  final String text;

  const NeuralineCoreChunk({
    required this.kind,
    required this.text,
  });

  const NeuralineCoreChunk.text(String text)
    : this(kind: NeuralineCoreChunkKind.text, text: text);

  const NeuralineCoreChunk.thinking(String text)
    : this(kind: NeuralineCoreChunkKind.thinking, text: text);
}

class NeuralineCoreSnapshot {
  final NeuralineCoreStatus status;
  final String message;
  final double progress;
  final String? modelPath;
  final NeuralineRuntimeKind runtimeKind;
  final String runtimeName;

  const NeuralineCoreSnapshot({
    required this.status,
    required this.message,
    required this.runtimeKind,
    required this.runtimeName,
    this.progress = 0,
    this.modelPath,
  });

  bool get isReady => status == NeuralineCoreStatus.ready;
}

abstract class NeuralineRuntime {
  NeuralineRuntimeKind get kind;
  String get name;
  bool get supportsManagedDownload;

  Future<NeuralineCoreSnapshot> bootstrap({
    void Function(NeuralineCoreSnapshot snapshot)? onProgress,
  });

  Future<NeuralineCoreSnapshot> downloadModel({
    void Function(NeuralineCoreSnapshot snapshot)? onProgress,
  });

  Stream<NeuralineCoreChunk> generateResponse(String prompt, {List<Map<String, String>> history = const []});

  Future<void> dispose();
}
