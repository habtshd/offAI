/// Contract for a local inference engine.
abstract interface class AiEngine {
  bool get isLoaded;

  Future<void> loadModel(String modelPath, {int contextLength = 512});

  Stream<String> generate(String prompt);

  Future<void> unloadModel();
}
