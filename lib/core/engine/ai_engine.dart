/// Contract for a local inference engine.
abstract interface class AiEngine {
  bool get isLoaded;
  Future<void> loadModel(String modelPath, {int contextLength = 512});
  /// Emits decoded text as it is generated, rather than waiting for completion.
  Stream<String> generate(String prompt, {int maxTokens = 256});
  Future<void> unloadModel();
}
