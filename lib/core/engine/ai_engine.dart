/// Contract for a local inference engine.
abstract interface class AiEngine {
  bool get isLoaded;

  Future<void> loadModel(String modelPath, {int contextLength = 512});

  /// Generates one complete response. The stream currently emits one chunk;
  /// incremental token streaming will be added separately.
  Stream<String> generate(String prompt, {int maxTokens = 256});

  Future<void> unloadModel();
}
