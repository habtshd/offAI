# OffAI

**An Android-first offline AI application built with Flutter.**

OffAI aims to make useful general-purpose AI available directly on mobile devices, with an emphasis on efficient local inference and a balanced experience on resource-constrained Android phones.

## Conversation context

Recent user and assistant turns are included in each Qwen3 prompt. The prompt builder limits history by message count and character budget to reduce context overflow. Character count only approximates token usage; the native engine still validates the actual context window.

## Project status

The Flutter chat interface, native C ABI adapter, Dart FFI worker isolate, persistent model catalogue, and automatic Qwen3 1.7B Q4_K_M setup flow are in place. The native adapter now contains greedy token generation, and chat prompts include a bounded window of recent conversation turns. The native C ABI now emits token-byte callbacks, Dart decodes them as a UTF-8 stream across the worker-isolate boundary, and the chat bubble updates as text arrives. This streaming implementation has not yet been compiled against llama.cpp or verified on a physical Android device.

## Planned architecture

- **Flutter / Dart:** application UI, chat experience, settings, and model setup.
- **AI engine interface:** a runtime-independent contract between the app and inference implementation.
- **Native inference:** llama.cpp through a stable C ABI and Dart FFI.
- **Background execution:** a dedicated Dart isolate owns native handles and serializes model lifecycle operations.
- **Local model catalogue:** records GGUF paths and metadata separately from model weights.
- **Default model delivery:** automatic first-launch download of Qwen3 1.7B Q4_K_M, followed by size and SHA-256 verification.
- **Local storage:** persistent catalogue entries, conversations, and app settings.

## Run locally

Install Flutter and the Android SDK, then run:

~~~powershell
flutter pub get
flutter test
flutter run
~~~

If the Android platform project is not present in your local checkout, generate it once:

~~~powershell
flutter create --platforms=android .
~~~

## Development roadmap

1. Establish and run the Flutter application foundation.
2. Build the chat experience.
3. Build llama.cpp for Android and add the OffAI native C ABI model lifecycle adapter.
4. Add the Dart FFI bridge for native model lifecycle.
5. Automate Android native build and package the ARM64 shared library.
6. Move native model lifecycle operations off the UI isolate.
7. Add a local GGUF model catalogue and persistence.
8. Configure verified automatic delivery of the default Qwen3 model.
9. Implement prompt tokenization, evaluation, and incremental token streaming.
10. Add generation cancellation and stop controls.
11. Add persistent local chat history.
12. Measure memory use, generation speed, battery impact, and stability on real devices.

## Important

OffAI should install its default model automatically; users should not have to manually import it. First-launch model delivery needs internet. Once the model is installed, inference is intended to run offline. Model file size alone does not determine whether it fits in memory; runtime buffers and context also consume RAM.


### Running OffAI

- **Android:** run `flutter run -d <android-device-id>` to use the native model setup flow. The native llama.cpp library must be built and packaged first.
- **Chrome/Web:** run `flutter run -d chrome` for a UI-only preview. Browser builds do not load GGUF files or execute llama.cpp because Dart FFI is unavailable on Flutter Web.
