# OffAI native inference layer

OffAI uses llama.cpp as its planned local GGUF inference runtime. The native dependency is intentionally not vendored into this repository.

## Initial Android target

The first target is arm64-v8a, using a CPU-first portable build. Device acceleration will only be enabled after compatibility and performance testing.

## Prepare the dependency

From the repository root in PowerShell:

~~~powershell
git clone https://github.com/ggml-org/llama.cpp native/llama.cpp
~~~

The dependency directory is ignored by Git. Do not commit the llama.cpp source tree or model weights into the OffAI repository.

## Build and package

Install Android NDK and CMake through Android SDK Manager. Set ANDROID_NDK (or ANDROID_NDK_HOME) to the installed NDK directory. If the Flutter Android project is absent, generate it once with flutter create --platforms=android ..

Then run:

~~~powershell
./scripts/build_android_native.ps1
~~~

The script configures and builds the native library for arm64-v8a, then copies liboffai_native.so into android/app/src/main/jniLibs/arm64-v8a/ for Gradle packaging. See docs/android-native-build.md for prerequisites and APK verification.

The CMake configuration links llama.cpp and ggml statically into the OffAI shared library to simplify Android packaging.

## Native API status

The adapter currently supports engine creation/destruction, GGUF model loading, context initialization, model unloading, loaded-state checks, and per-engine error messages. Token generation is not implemented yet. The Dart FFI wrapper exists, but native loading and runtime integration still require Android build and physical-device verification.

The exported C ABI is declared in native/include/offai_native.h. Keep this interface independent of llama.cpp types so Dart does not depend on upstream C++ headers.

## Memory note

A model's file size is not its full runtime memory requirement. Model weights, context/KV cache, compute buffers, and application memory all contribute to RAM use. Start with a small context and measure on the target device.
