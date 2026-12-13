# OffAI Dart FFI integration

The Dart wrapper communicates with offai_native through a dedicated worker
isolate. The worker owns the native library, engine pointer, and function
pointers; no native pointer crosses an isolate boundary.

## Supported operations

- Open and close the native engine.
- Load and unload a GGUF model.
- Generate a response from a prompt using llama.cpp greedy sampling.
- Return the completed UTF-8 response to the Flutter isolate.

The current generate() stream emits one completed response chunk. It is not
incremental token streaming yet. The native generation call runs on the worker
isolate, so it does not block Flutter's UI isolate.

## Prompt format

The first generation milestone uses the Qwen3 chat format:

~~~text
<|im_start|>user
Your prompt
<|im_end|>
<|im_start|>assistant
~~~

Conversation history, model-specific template discovery, stop controls,
streaming callbacks, and sampling settings are future work.

## Current limitations

- Native generation currently uses greedy sampling and a maximum of 1024
  generated tokens per request.
- The native layer clears the KV cache before each request. Multi-turn memory
  is not implemented.
- The current prompt is rejected if it does not fit the model context.
- Only Android arm64-v8a is targeted by the native build script.
- The native C++ API has not yet been compiled against an installed llama.cpp
  checkout or exercised on a physical Android device.

## Build

Follow docs/android-native-build.md and native/README.md to prepare llama.cpp,
Android NDK, and the Flutter Android project. Then run flutter pub get and
build the Android app. Chrome is a UI preview only; Dart FFI is not available
in browser builds.
