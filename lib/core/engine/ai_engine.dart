/// Contract for a local inference engine.
///
/// The first implementation will connect this interface to llama.cpp.
/// Keeping the interface independent of the native runtime lets us replace
/// or upgrade the inference engine without rewriting the chat UI.
abstract interface class AiEngine {
  bool get isLoaded;

  Future<void> loadModel(String modelPath);

  Stream<String> generate(String prompt);

  Future<void> unloadModel();
}
