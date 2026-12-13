# OffAI Dart FFI integration

The Dart wrapper in lib/core/engine/native_ai_engine.dart communicates with
offai_native through a dedicated Dart worker isolate.

## Current capabilities

- Start a worker isolate and open liboffai_native.so inside that isolate.
- Create and dispose the native engine handle without sending native pointers
  between isolates.
- Load a GGUF file from an absolute Android filesystem path.
- Unload the current model.
- Receive native loading errors and update the cached loaded state.

## Background execution design

The UI isolate owns the Dart NativeAiEngine object and sends small command
messages to the worker. The worker owns the DynamicLibrary, native function
pointers, and OffAiEngine pointer for its entire lifetime.

Supported worker commands are load, unload, and dispose. Each request has an
integer ID and a response. The worker executes native calls sequentially, so a
model load cannot overlap another operation on the same native handle.

Create the engine asynchronously:

~~~dart
final engine = await NativeAiEngine.open();
try {
  await engine.loadModel('/absolute/path/to/model.gguf');
  if (engine.isLoaded) {
    await engine.unloadModel();
  }
} finally {
  await engine.dispose();
}
~~~

Do not call dispose while another operation is pending. The worker owns native
resource cleanup and is stopped after the dispose response.

## Current limitations

- Tokenization, prompt evaluation, token streaming, cancellation, and text
  generation are not implemented. generate() intentionally throws
  UnsupportedError rather than returning a fake answer.
- The context size is currently 512 tokens and the CPU thread count is 2.
- Only Android is supported by the native library loader.
- The shared library must be built for Android arm64-v8a and packaged as
  lib/arm64-v8a/liboffai_native.so in the APK.
- Worker-isolate lifecycle code has been committed, but it has not yet been
  compiled or exercised on a physical Android device.

## Dependency setup

Run:

~~~powershell
flutter pub get
~~~

The ffi package supplies UTF-8 allocation helpers. See
docs/android-native-build.md for native build and APK packaging instructions.

## Safety notes

Never pass a native pointer or native function pointer through an isolate
message. Keep all native handles inside the worker that created them. The
worker isolate prevents synchronous llama.cpp model loading from freezing the
Flutter UI isolate; it does not yet provide inference generation or cancellation.
