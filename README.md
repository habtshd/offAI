# OffAI

**An Android-first offline AI application built with Flutter.**

OffAI aims to make useful general-purpose AI available directly on mobile devices, with an emphasis on efficient local inference and a balanced experience on resource-constrained Android phones.

## Amharic

OffAI can chat in Amharic and English. The default model was chosen by running the same Amharic prompts through five small models; see [the results](docs/amharic-check/results.md). Like any small model, it makes mistakes, so check important facts.

## Conversation context

Recent user and assistant turns are included in each Gemma 4 prompt. The prompt builder limits history by message count and character budget to reduce context overflow. Character count only approximates token usage; the native engine still validates the actual context window.

## Project status

The Flutter chat interface, native C ABI adapter, Dart FFI worker isolate, persistent model catalogue, and automatic Gemma 4 E2B setup flow are in place. Native source includes prompt tokenization, evaluation, sampled token generation, and callback-based streaming. The llama.cpp dependency is now pinned to a reviewed commit for reproducible builds. CI compiles the native adapter against that revision and builds an Android APK. The app has not yet been verified on a physical Android device.

## Planned architecture

- **Flutter / Dart:** application UI, chat experience, settings, and model setup.
- **AI engine interface:** a runtime-independent contract between the app and inference implementation.
- **Native inference:** llama.cpp through a stable C ABI and Dart FFI.
- **Background execution:** a dedicated Dart isolate owns native handles and serializes model lifecycle operations.
- **Local model catalogue:** records GGUF paths and metadata separately from model weights.
- **Default model delivery:** automatic first-launch download of Gemma 4 E2B (2.6 GB), followed by size and SHA-256 verification.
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

## Build the native Android engine

Install Git, CMake, Android SDK and NDK. Set `ANDROID_NDK` to the installed NDK directory, then run:

~~~powershell
./scripts/build_android_native.ps1
~~~

The script fetches the exact llama.cpp revision in `native/LLAMA_CPP_VERSION`, builds the ARM64 shared library, and packages it under `android/app/src/main/jniLibs/arm64-v8a/`. See [the native build guide](docs/android-native-build.md).

## Important

OffAI should install its default model automatically; users should not have to manually import it. First-launch model delivery needs internet. Once the model is installed, inference is intended to run offline. Model file size alone does not determine whether it fits in memory; runtime buffers and context also consume RAM.

### Running OffAI

- **Android:** run `flutter run -d <android-device-id>` after building and packaging the native library.
- **Chrome/Web:** run `flutter run -d chrome` for a UI-only preview. Browser builds do not load GGUF files or execute llama.cpp because Dart FFI is unavailable on Flutter Web.
