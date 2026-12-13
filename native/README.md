# OffAI native inference layer

OffAI uses llama.cpp as its local GGUF inference runtime. The dependency is
not vendored into this repository.

## Prepare llama.cpp

From the repository root in PowerShell:

~~~powershell
git clone https://github.com/ggml-org/llama.cpp native/llama.cpp
~~~

The dependency directory is ignored by Git. Do not commit llama.cpp source or
model weights into the OffAI repository.

## Build

Install Android NDK and CMake through Android SDK Manager. Set ANDROID_NDK (or
ANDROID_NDK_HOME) to the installed NDK directory. If the Flutter Android
project is absent, generate it once with:

~~~powershell
flutter create --platforms=android .
~~~

Then run:

~~~powershell
./scripts/build_android_native.ps1
~~~

The script builds arm64-v8a and copies liboffai_native.so into
android/app/src/main/jniLibs/arm64-v8a/ for Gradle packaging.

## Native API

The C ABI supports engine lifecycle, GGUF loading, model state, and text
generation. offai_generate tokenizes a prompt, evaluates it, samples tokens,
and writes a complete UTF-8 response into a caller-provided buffer. The first
implementation uses greedy sampling and clears the KV cache for each request.

The Dart wrapper calls native operations from a dedicated isolate. Generation
is currently returned as one complete response rather than incremental token
streaming. Verify the llama.cpp API compatibility and test on a physical
Android arm64 device before treating this as a working release.

## Memory

A model file's size is not its full runtime memory requirement. Weights,
context/KV cache, compute buffers, and application memory all contribute to
RAM use. Start with a small context and measure on target devices.
