/// Contract for a local inference engine.
abstract interface class AiEngine {
  bool get isLoaded;

  /// The CPU build, thread count and device memory in use.
  String get runtimeInfo;
  Future<void> loadModel(String modelPath, {int contextLength = 512});

  /// Returns available bytes for the filesystem containing [path].
  /// A negative value means the native runtime could not determine capacity.
  Future<int> getAvailableStorageBytes(String path);

  /// Emits decoded text as it is generated, rather than waiting for completion.
  Stream<String> generate(String prompt, {int maxTokens = 256});
  Future<void> unloadModel();
}
