import 'dart:ffi';
import 'dart:io';
import 'dart:async';
import 'package:ffi/ffi.dart';

typedef LlamaInitNative = Int32 Function(Int32 nCtx, Int32 nThreads);
typedef LlamaInit = int Function(int nCtx, int nThreads);

typedef LlamaFreeNative = Void Function();
typedef LlamaFree = void Function();

typedef LlamaLoadModelFromFileNative = Pointer<Void> Function(Pointer<Utf8> path);
typedef LlamaLoadModelFromFile = Pointer<Void> Function(Pointer<Utf8> path);

typedef LlamaFreeModelNative = Void Function(Pointer<Void> model);
typedef LlamaFreeModel = void Function(Pointer<Void> model);

typedef LlamaNewContextNative = Pointer<Void> Function(Pointer<Void> model, Int32 nCtx, Int32 nCtxBatch, Int32 nThreads);
typedef LlamaNewContext = Pointer<Void> Function(Pointer<Void> model, int nCtx, int nCtxBatch, int nThreads);

typedef LlamaFreeContextNative = Void Function(Pointer<Void> ctx);
typedef LlamaFreeContext = void Function(Pointer<Void> ctx);

typedef LlamaTokenizeNative = Int32 Function(Pointer<Void> model, Pointer<Utf8> text, Pointer<Int32> tokens, Int32 nMaxTokens, Int32 addBos, Int32 special);
typedef LlamaTokenize = int Function(Pointer<Void> model, Pointer<Utf8> text, Pointer<Int32> tokens, int nMaxTokens, int addBos, int special);

typedef LlamaDetokenizeNative = Int32 Function(Pointer<Void> ctx, Pointer<Int32> tokens, Int32 nTokens, Pointer<Utf8> output, Int32 nMaxTokens);
typedef LlamaDetokenize = int Function(Pointer<Void> ctx, Pointer<Int32> tokens, int nTokens, Pointer<Utf8> output, int nMaxTokens);

typedef LlamaEvalNative = Int32 Function(Pointer<Void> ctx, Pointer<Int32> tokens, Int32 nTokens, Int32 nPast, Int32 nThreads);
typedef LlamaEval = int Function(Pointer<Void> ctx, Pointer<Int32> tokens, int nTokens, int nPast, int nThreads);

typedef LlamaSampleTopPTemperatureNative = Int32 Function(Pointer<Void> ctx, Int32 nPrev, Float topP, Float temperature, Int32 minKeep, Int32 nThreads);
typedef LlamaSampleTopPTemperature = int Function(Pointer<Void> ctx, int nPrev, double topP, double temperature, int minKeep, int nThreads);

typedef LlamaTokenToStrNative = Pointer<Utf8> Function(Pointer<Void> model, Int32 token);
typedef LlamaTokenToStr = Pointer<Utf8> Function(Pointer<Void> model, int token);

typedef LlamaTokenBosNative = Int32 Function(Pointer<Void> model);
typedef LlamaTokenBos = int Function(Pointer<Void> model);

typedef LlamaTokenEosNative = Int32 Function(Pointer<Void> model);
typedef LlamaTokenEos = int Function(Pointer<Void> model);

typedef LlamaTokenNlNative = Int32 Function(Pointer<Void> model);
typedef LlamaTokenNl = int Function(Pointer<Void> model);

typedef LlamaGetVocabularySizeNative = Int32 Function(Pointer<Void> model);
typedef LlamaGetVocabularySize = int Function(Pointer<Void> model);

typedef LlamaGetModelNTokensNative = Int32 Function(Pointer<Void> model);
typedef LlamaGetModelNTokens = int Function(Pointer<Void> model);

final _calloc = calloc;

class LlamaCpp {
  late final DynamicLibrary _lib;
  late final LlamaInit llamaInit;
  late final LlamaFree llamaFree;
  late final LlamaLoadModelFromFile llamaLoadModelFromFile;
  late final LlamaFreeModel llamaFreeModel;
  late final LlamaNewContext llamaNewContextWithModel;
  late final LlamaFreeContext llamaFreeContext;
  late final LlamaTokenize llamaTokenize;
  late final LlamaDetokenize llamaDetokenize;
  late final LlamaEval llamaEval;
  late final LlamaSampleTopPTemperature llamaSampleTopPTemperature;
  late final LlamaTokenToStr llamaTokenToStr;
  late final LlamaTokenBos llamaTokenBos;
  late final LlamaTokenEos llamaTokenEos;
  late final LlamaTokenNl llamaTokenNl;
  late final LlamaGetVocabularySize llamaGetVocabSize;
  late final LlamaGetModelNTokens llamaGetNTokens;

  LlamaCpp._();

  factory LlamaCpp() {
    String libraryPath;
    if (Platform.isWindows) {
      libraryPath = 'llama.dll';
    } else if (Platform.isMacOS) {
      libraryPath = 'libllama.dylib';
    } else {
      libraryPath = 'libllama.so';
    }

    final lib = DynamicLibrary.open(libraryPath);
    return LlamaCpp._fromLib(lib);
  }

  factory LlamaCpp.fromPath(String libraryPath) {
    final lib = DynamicLibrary.open(libraryPath);
    return LlamaCpp._fromLib(lib);
  }

  factory LlamaCpp._fromLib(DynamicLibrary lib) {
    final instance = LlamaCpp._();
    instance._lib = lib;

    instance.llamaInit = lib
        .lookup<NativeFunction<LlamaInitNative>>('llama_init')
        .asFunction<LlamaInit>();

    instance.llamaFree = lib
        .lookup<NativeFunction<LlamaFreeNative>>('llama_free')
        .asFunction<LlamaFree>();

    instance.llamaLoadModelFromFile = lib
        .lookup<NativeFunction<LlamaLoadModelFromFileNative>>('llama_load_model_from_file')
        .asFunction<LlamaLoadModelFromFile>();

    instance.llamaFreeModel = lib
        .lookup<NativeFunction<LlamaFreeModelNative>>('llama_free_model')
        .asFunction<LlamaFreeModel>();

    instance.llamaNewContextWithModel = lib
        .lookup<NativeFunction<LlamaNewContextNative>>('llama_new_context_with_model')
        .asFunction<LlamaNewContext>();

    instance.llamaFreeContext = lib
        .lookup<NativeFunction<LlamaFreeContextNative>>('llama_free_context')
        .asFunction<LlamaFreeContext>();

    instance.llamaTokenize = lib
        .lookup<NativeFunction<LlamaTokenizeNative>>('llama_tokenize')
        .asFunction<LlamaTokenize>();

    instance.llamaDetokenize = lib
        .lookup<NativeFunction<LlamaDetokenizeNative>>('llama_detokenize')
        .asFunction<LlamaDetokenize>();

    instance.llamaEval = lib
        .lookup<NativeFunction<LlamaEvalNative>>('llama_eval')
        .asFunction<LlamaEval>();

    instance.llamaSampleTopPTemperature = lib
        .lookup<NativeFunction<LlamaSampleTopPTemperatureNative>>('llama_sample_top_pt_temperature')
        .asFunction<LlamaSampleTopPTemperature>();

    instance.llamaTokenToStr = lib
        .lookup<NativeFunction<LlamaTokenToStrNative>>('llama_token_to_str')
        .asFunction<LlamaTokenToStr>();

    instance.llamaTokenBos = lib
        .lookup<NativeFunction<LlamaTokenBosNative>>('llama_token_bos')
        .asFunction<LlamaTokenBos>();

    instance.llamaTokenEos = lib
        .lookup<NativeFunction<LlamaTokenEosNative>>('llama_token_eos')
        .asFunction<LlamaTokenEos>();

    instance.llamaTokenNl = lib
        .lookup<NativeFunction<LlamaTokenNlNative>>('llama_token_nl')
        .asFunction<LlamaTokenNl>();

    instance.llamaGetVocabSize = lib
        .lookup<NativeFunction<LlamaGetVocabularySizeNative>>('llama_get_vocab_size')
        .asFunction<LlamaGetVocabularySize>();

    instance.llamaGetNTokens = lib
        .lookup<NativeFunction<LlamaGetModelNTokensNative>>('llama_get_n_tokens')
        .asFunction<LlamaGetModelNTokens>();

    return instance;
  }

  void init(int nCtx, int nThreads) {
    llamaInit(nCtx, nThreads);
  }

  void shutdown() {
    llamaFree();
  }

  Pointer<Void> loadModel(String path) {
    final nativePath = path.toNativeUtf8();
    final result = llamaLoadModelFromFile(nativePath);
    calloc.free(nativePath);
    return result;
  }

  void freeModel(Pointer<Void> model) {
    llamaFreeModel(model);
  }

  Pointer<Void> createContext(Pointer<Void> model, int nCtx, int nCtxBatch, int nThreads) {
    return llamaNewContextWithModel(model, nCtx, nCtxBatch, nThreads);
  }

  void freeContext(Pointer<Void> ctx) {
    llamaFreeContext(ctx);
  }

  List<int> tokenize(Pointer<Void> model, String text, {bool addBos = true, bool special = false, int maxTokens = 512}) {
    final nativeText = text.toNativeUtf8();
    final tokensPtr = _calloc<Int32>(maxTokens);
    final count = llamaTokenize(model, nativeText, tokensPtr, maxTokens, addBos ? 1 : 0, special ? 1 : 0);
    final tokens = <int>[];
    for (int i = 0; i < count; i++) {
      tokens.add(tokensPtr[i]);
    }
    _calloc.free(tokensPtr);
    calloc.free(nativeText);
    return tokens;
  }

String detokenize(Pointer<Void> ctx, List<int> tokens) {
    if (tokens.isEmpty) return '';
    final tokensPtr = calloc<Int32>(tokens.length);
    for (int i = 0; i < tokens.length; i++) {
      tokensPtr[i] = tokens[i];
    }
    final buffer = calloc<Uint8>(8192).cast<Utf8>();
    final count = llamaDetokenize(ctx, tokensPtr, tokens.length, buffer, 8192);
    calloc.free(tokensPtr);
    if (count <= 0) {
      calloc.free(buffer);
      return '';
    }
    final result = buffer.toDartString();
    calloc.free(buffer);
    return result;
  }

  int eval(Pointer<Void> ctx, List<int> tokens, int nPast, int nThreads) {
    if (tokens.isEmpty) return 0;
    final tokensPtr = _calloc<Int32>(tokens.length);
    for (int i = 0; i < tokens.length; i++) {
      tokensPtr[i] = tokens[i];
    }
    final result = llamaEval(ctx, tokensPtr, tokens.length, nPast, nThreads);
    _calloc.free(tokensPtr);
    return result;
  }

  int sampleTopPTemperature(Pointer<Void> ctx, int nPrev, double topP, double temperature, int minKeep, int nThreads) {
    return llamaSampleTopPTemperature(ctx, nPrev, topP, temperature, minKeep, nThreads);
  }

  String tokenToString(Pointer<Void> model, int token) {
    final ptr = llamaTokenToStr(model, token);
    if (ptr == nullptr) return '';
    return ptr.toDartString();
  }

  int getBosToken(Pointer<Void> model) => llamaTokenBos(model);
  int getEosToken(Pointer<Void> model) => llamaTokenEos(model);
  int getNlToken(Pointer<Void> model) => llamaTokenNl(model);
  int getVocabularySize(Pointer<Void> model) => llamaGetVocabSize(model);
  int getModelNTokens(Pointer<Void> model) => llamaGetNTokens(model);
}

class LlamaModel {
  final LlamaCpp _llama;
  final Pointer<Void> _model;
  final int _nCtx;
  final int _nThreads;
  Pointer<Void>? _context;

  LlamaModel(this._llama, this._model, {int nCtx = 2048, int nThreads = 4})
      : _nCtx = nCtx,
        _nThreads = nThreads {
    _context = _llama.createContext(_model, nCtx, nCtx, nThreads);
  }

  Pointer<Void> get model => _model;
  Pointer<Void>? get context => _context;
  int get nCtx => _nCtx;
  int get nThreads => _nThreads;

  int getBosToken() => _llama.getBosToken(_model);
  int getEosToken() => _llama.getEosToken(_model);
  int getNlToken() => _llama.getNlToken(_model);
  int getVocabularySize() => _llama.getVocabularySize(_model);

  List<int> tokenize(String text, {bool addBos = true, bool special = false}) {
    return _llama.tokenize(_model, text, addBos: addBos, special: special, maxTokens: _nCtx);
  }

  String detokenize(List<int> tokens) {
    if (_context == null) return '';
    return _llama.detokenize(_context!, tokens);
  }

  String tokenToString(int token) {
    return _llama.tokenToString(_model, token);
  }

  int eval(List<int> tokens, int nPast) {
    if (_context == null) return -1;
    return _llama.eval(_context!, tokens, nPast, _nThreads);
  }

  int sample(double topP, double temperature, int nPrev, {int minKeep = 1}) {
    if (_context == null) return -1;
    return _llama.sampleTopPTemperature(_context!, nPrev, topP, temperature, minKeep, _nThreads);
  }

  Stream<String> generate(
    String prompt, {
    double temperature = 0.7,
    double topP = 0.9,
    int maxTokens = 256,
    void Function(int tokensGen, int totalTokens)? onToken,
  }) async* {
    if (_context == null) {
      throw StateError('Model context is not initialized');
    }

    final tokens = tokenize(prompt);
    final bos = getBosToken();
    if (tokens.isEmpty || tokens.first != bos) {
      tokens.insert(0, bos);
    }

    int nPast = 0;
    final nMaxTokens = tokens.length + maxTokens;
    final eos = getEosToken();

    for (final token in tokens) {
      eval([token], nPast);
      nPast++;
    }

    var lastToken = tokens.isNotEmpty ? tokens.last : bos;
    var tokenCount = 0;

    while (nPast < nMaxTokens) {
      final nextToken = sample(topP, temperature, lastToken);
      if (nextToken == -1 || nextToken == eos) break;

      final text = tokenToString(nextToken);
      if (text.isNotEmpty) {
        yield text;
        tokenCount++;
        onToken?.call(tokenCount, nPast);
      }

      eval([nextToken], nPast);
      nPast++;
      lastToken = nextToken;

      if (nPast >= _nCtx && maxTokens > _nCtx) break;
    }
  }

  void dispose() {
    if (_context != null) {
      _llama.freeContext(_context!);
      _context = null;
    }
  }
}