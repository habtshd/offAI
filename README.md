# OffAI

**An Android-first offline AI application built with Flutter.**

OffAI aims to make useful general-purpose AI available directly on mobile devices, with an emphasis on efficient local inference and a balanced experience on resource-constrained Android phones.

## Project status

This repository currently contains the initial Flutter application foundation. The native inference runtime is **not integrated yet**.

## Planned architecture

- **Flutter / Dart:** application UI, chat experience, settings, and model management.
- **AI engine interface:** a runtime-independent contract between the app and inference implementation.
- **Native inference:** planned integration with llama.cpp through Android native code / Dart FFI.
- **Local model files:** quantized GGUF models stored on the device.
- **Local storage:** planned persistence for conversations and app settings.

## Initial structure

```text
lib/
├── app/
│   └── offai_app.dart
├── core/
│   ├── engine/
│   │   └── ai_engine.dart
│   └── models/
│       └── ai_message.dart
├── features/
│   └── chat/
│       └── presentation/
│           └── chat_page.dart
└── main.dart
test/
└── widget_test.dart
```

## Run locally

Install Flutter and the Android SDK, then run:

```bash
flutter pub get
flutter test
flutter run
```

To generate the Android platform project files if they are not present in your local checkout:

```bash
flutter create --platforms=android .
```

## Development roadmap

1. Establish and run the Flutter application foundation.
2. Integrate the local inference runtime.
3. Load a GGUF model from Android device storage.
4. Implement token streaming and background inference.
5. Measure memory use, generation speed, battery impact, and stability on real devices.
6. Add model management and persistent local chat history.

## Important

Model weights are not stored in this repository. Large model files should be downloaded and managed separately on the device.
