# OffAI

**An Android-first offline AI application built with Flutter.**

[![OffAI demo: internet off, a question in Amharic, and the answer](docs/demo/preview.jpg)](docs/demo/offai-demo.mp4)

**[Watch the 30-second demo](docs/demo/offai-demo.mp4)**, recorded on a real phone in airplane mode. Typing is shown at 3× speed and the answer at 8×.

OffAI aims to make useful general-purpose AI available directly on mobile devices, with an emphasis on efficient local inference and Amharic support.

## Amharic

OffAI can chat in Amharic and English. The default model was chosen by running the same Amharic prompts through five small models; see [the results](docs/amharic-check/results.md). Like any small model, it makes mistakes, so check important facts.

## Conversation context

Recent user and assistant turns are included in each Gemma 4 prompt. The prompt builder limits history by message count and character budget to reduce context overflow. Character count only approximates token usage; the native engine still validates the actual context window.

## Project status

OffAI is early and experimental.

- **Working:** chat interface, resumable and verified model download, offline text generation, and Amharic and English replies in automated tests on ARM servers.
- **Phones:** OffAI has answered in Amharic on one phone in airplane mode. In that recording, the first words took about 9 seconds and two short paragraphs about 65 seconds. Speed still needs work, and phone reports are welcome.
- **Memory:** the default model used about 4 GB in tests, so phones with little RAM may struggle or fail.
- **Not built yet:** saved conversations, a stop button, formatted replies, and a choice of models.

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

## Contributing

Phone tests, Amharic reviews and code are all welcome. See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

OffAI is released under the [MIT license](LICENSE). The default model, Gemma 4 E2B, is downloaded separately and has its own Apache-2.0 license.
