# OffAI Dart FFI integration

The Dart wrapper communicates with offai_native through a dedicated worker
isolate. The worker owns the native library, engine pointer, and function
pointers; no native pointer crosses an isolate boundary.

## Supported operations

- Open and close the native engine.
- Load and unload a GGUF model.
- Generate text incrementally through a native token callback.
- Copy token bytes across the isolate boundary and decode UTF-8 as a stream.
- Update the chat assistant bubble as text arrives.

The native callback is synchronous on the worker isolate. It copies each token
piece before returning to C++; the UI isolate receives copied byte chunks.
`Utf8Decoder` joins token fragments safely, including
multi-byte UTF-8 characters that may span token boundaries.

## Prompt format

The first generation milestone uses the Qwen3 chat format:

~~~text
<|im_start|>user
Your prompt
<|im_end|>
<|im_start|>assistant
~~~

## Current limitations

- Generation uses greedy sampling and a maximum of 1024 generated tokens.
- There is no stop/cancel operation yet. Cancelling a Dart subscription stops
  delivery to that listener but does not interrupt native inference.
- The native layer clears the KV cache before each request; the app supplies
  recent conversation turns again as prompt text.
- The current prompt is rejected if it does not fit the model context.
- Only Android arm64-v8a is targeted by the native build script.
- The native C++ API has not yet been compiled against an installed llama.cpp
  checkout or exercised on a physical Android device.

## Build

Follow docs/android-native-build.md and native/README.md to prepare llama.cpp,
Android NDK, and the Flutter Android project. Then run flutter pub get and
build the Android app. Chrome is a UI preview only; Dart FFI is not available
in browser builds.
