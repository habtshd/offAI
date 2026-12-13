# OffAI

**An Android-first offline AI application built with Flutter.**

OffAI aims to make useful general-purpose AI available directly on mobile devices, with an emphasis on efficient local inference and a balanced experience on resource-constrained Android phones.

## Project status

The Flutter chat interface, native C ABI model-lifecycle adapter, Dart FFI wrapper, worker-isolate lifecycle, and persistent model catalogue are in place. OffAI's default model is now selected and configured as Qwen3 1.7B Q4_K_M. Its GGUF downloader streams to app-managed storage and verifies the exact byte count and SHA-256 before accepting the file. First-launch setup is not yet wired into the app. Android native compilation and device execution have not been verified. Token generation is not implemented, and the chat interface does not yet produce AI responses.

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
9. Implement prompt tokenization, evaluation, streaming generation, and cancellation.
10. Integrate first-launch model setup, model status/progress UI, and persistent local chat history.
11. Measure memory use, generation speed, battery impact, and stability on real devices.

## Important

OffAI should install its default model automatically; users should not have to manually import it. First-launch model delivery needs internet. Once the model is installed, inference is intended to run offline. Model file size alone does not determine whether it fits in memory; runtime buffers and context also consume RAM.
