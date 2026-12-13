# OffAI Dart FFI integration

The Dart wrapper in `lib/core/engine/native_ai_engine.dart` binds to the
`offai_native` C ABI exported by `liboffai_native.so`.

## Current capabilities

- Create and dispose a native engine handle.
- Load a GGUF file from an absolute Android filesystem path.
- Query whether a model is loaded.
- Unload the current model.
- Read native error messages.

## Current limitations

- Token generation is not implemented yet. Calling `generate` intentionally
  throws `UnsupportedError` rather than returning a fake response.
- The initial model context is 512 tokens and the CPU thread count is 2.
- Native model loading currently executes synchronously inside the FFI call.
  Do not connect it to a production UI action until it is moved to a dedicated
  worker isolate and cancellation/lifecycle behavior is tested.
- The Android Gradle/CMake packaging step is not configured in this repository
  yet. The Android platform project must be generated and the native shared
  library packaged before `DynamicLibrary.open` can succeed.

## Dependency setup

Run:

```powershell
flutter pub get
```

The `ffi` package supplies UTF-8 allocation helpers. The native library itself
must be built for Android `arm64-v8a` and packaged as
`lib/arm64-v8a/liboffai_native.so` in the APK.

## Example lifecycle

```dart
final engine = NativeAiEngine.open();
try {
  await engine.loadModel('/absolute/path/to/model.gguf');
  final ready = engine.isLoaded;
  // Token generation will be connected in a later milestone.
  if (ready) {
    await engine.unloadModel();
  }
} finally {
  engine.dispose();
}
```

Do not call `dispose` while another native operation is running.
