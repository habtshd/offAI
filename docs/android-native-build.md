# Android native build and packaging

This guide builds the OffAI C ABI library for Android and copies it into the Flutter Android project's standard JNI library directory.

## Requirements

- Flutter and an Android SDK installation.
- Android NDK and CMake installed through Android Studio's SDK Manager.
- Git available on PATH.
- An Android ARM64 device (the current build supports `arm64-v8a` only).

If the Android platform directory is absent, run once from the repository root:

~~~powershell
flutter create --platforms=android .
~~~

Do not overwrite an existing Android project without reviewing its changes.

## Build and package

Set the NDK path in the current PowerShell session (adjust the version/path):

~~~powershell
$env:ANDROID_NDK = "$env:LOCALAPPDATA/Android/Sdk/ndk/<installed-version>"
~~~

From the repository root:

~~~powershell
./scripts/build_android_native.ps1
~~~

The script automatically clones llama.cpp if needed, fetches the exact revision recorded in `native/LLAMA_CPP_VERSION`, verifies the checkout, builds the Release Android library, and copies `liboffai_native.so` to:

~~~text
android/app/src/main/jniLibs/arm64-v8a/liboffai_native.so
~~~

The pinned revision is recorded as a full Git commit, not a moving branch name. If you have modified the llama.cpp checkout locally, the script stops rather than discarding your changes.

## Verify the Android package

After the native script succeeds, build the Flutter app:

~~~powershell
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
~~~

Inspect the APK to confirm it contains `lib/arm64-v8a/liboffai_native.so`. A successful APK build verifies packaging, not successful model inference on a physical device.

## Current limitations

- Only the Android `arm64-v8a` ABI is configured.
- The Dart FFI worker owns native handles and runs model operations away from the UI isolate.
- Native tokenization, prompt evaluation, greedy sampling, and callback-based token streaming are implemented in source, but have not yet been compiled against the pinned llama.cpp revision or verified on a physical Android device.
- Stream cancellation currently stops Dart-side delivery only; it does not interrupt native inference.
- No successful native build or device inference test is claimed by this documentation.
