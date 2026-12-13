# Android native build and packaging

This guide builds the OffAI C ABI library for Android and copies it into the Flutter Android project's standard JNI library directory.

## Requirements

- Flutter and an Android SDK installation.
- Android NDK and CMake installed through Android Studio's SDK Manager.
- CMake available on PATH.
- A local clone of llama.cpp in native/llama.cpp.
- The Flutter Android platform project present in android/.

If the Android platform directory is absent, run once from the repository root:

~~~powershell
flutter create --platforms=android .
~~~

Do not overwrite an existing Android project without reviewing its changes.

Clone the native dependency:

~~~powershell
git clone https://github.com/ggml-org/llama.cpp native/llama.cpp
~~~

Set the NDK path in the current PowerShell session (adjust the version/path):

~~~powershell
$env:ANDROID_NDK = "$env:LOCALAPPDATA/Android/Sdk/ndk/<installed-version>"
~~~

## Build and package

From the repository root:

~~~powershell
./scripts/build_android_native.ps1
~~~

The script currently supports only arm64-v8a. It configures a Release Android build, compiles the native target, and copies liboffai_native.so to:

~~~text
android/app/src/main/jniLibs/arm64-v8a/liboffai_native.so
~~~

Android Gradle Plugin packages shared libraries placed under the matching src/main/jniLibs/<abi>/ directory. The CMake configuration links llama.cpp and ggml as static dependencies so the OffAI adapter is intended to be the single native shared library to package.

## Verify the Android package

After the native script succeeds, build the Flutter app:

~~~powershell
flutter pub get
flutter build apk --debug
~~~

Inspect the APK to confirm it contains lib/arm64-v8a/liboffai_native.so. A successful APK build verifies packaging, not successful model inference on a physical device.

## Current limitations

- Only the Android arm64-v8a ABI is configured.
- The app must still load the library and exercise the FFI lifecycle on-device.
- The Dart FFI wrapper currently performs model loading synchronously; do not connect that operation to a production UI until it is moved off the UI isolate.
- Tokenization, prompt evaluation, token streaming, cancellation, and generation are not implemented yet.
- No build or device test is claimed by this documentation. Run the commands above in an environment with the required Android toolchain.
