# OffAI

**An Android-first offline AI application built with Flutter.**

OffAI aims to make useful general-purpose AI available directly on mobile devices, with an emphasis on efficient local inference and a balanced experience on resource-constrained Android phones.

## Project status

The Flutter chat interface, native C ABI model-lifecycle adapter, Dart FFI wrapper, and dedicated worker-isolate lifecycle are in place. The model catalogue supports JSON serialization, chat/embedding separation, persistent file storage, and importing GGUF files from readable filesystem paths into managed storage. Android native compilation and device execution have not yet been verified. Token generation is not implemented, and the chat interface does not send messages to a cloud service or simulate AI responses.

## Planned architecture

- **Flutter / Dart:** application UI, chat experience, settings, and model management.
- **AI engine interface:** a runtime-independent contract between the app and inference implementation.
- **Native inference:** llama.cpp through a stable C ABI and Dart FFI.
- **Background execution:** a dedicated Dart isolate owns native handles and serializes model lifecycle operations.
- **Local model catalogue:** records GGUF paths and metadata separately from model weights.
- **Local model files:** quantized GGUF models stored in app-managed device storage.
- **Local storage:** planned persistence for conversations, catalogue entries, and app settings.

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
2. Build and test the chat experience.
3. Build llama.cpp for Android and add the OffAI native C ABI model lifecycle adapter.
4. Add the Dart FFI bridge for native model lifecycle.
5. Automate Android native build and package the ARM64 shared library.
6. Move native model lifecycle operations off the UI isolate.
7. Add a local GGUF model catalogue and persistence.
8. Implement prompt tokenization, evaluation, streaming generation, and cancellation.
9. Measure memory use, generation speed, battery impact, and stability on real devices.
10. Add Android document-picker integration, model management UI, and persistent local chat history.

## Important

Model weights are not stored in this repository. Importing a model creates a managed copy and therefore requires additional free storage approximately equal to the model file size. File size alone does not determine whether a model fits in memory; runtime buffers and context also consume RAM.
