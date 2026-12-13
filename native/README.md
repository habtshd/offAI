# OffAI native inference layer

OffAI plans to use [llama.cpp](https://github.com/ggml-org/llama.cpp) as its
local GGUF inference runtime. The native dependency is intentionally not
vendored into this repository.

## Initial target

The first Android target is `arm64-v8a`. The initial build is CPU-first and
portable. Device-specific acceleration will only be enabled after compatibility
and performance testing.

## Prepare the dependency

From the repository root in PowerShell:

```powershell
git clone https://github.com/ggml-org/llama.cpp native/llama.cpp
```

The dependency directory is ignored by Git. Do not commit the llama.cpp source
tree or model weights into the OffAI repository.

## Configure an Android build

Install Android NDK and CMake through Android SDK Manager. Set
`ANDROID_NDK` to the installed NDK directory, then run from the repository root:

```powershell
cmake -S native -B build/native-android -DCMAKE_BUILD_TYPE=Release -DCMAKE_TOOLCHAIN_FILE="$env:ANDROID_NDK/build/cmake/android.toolchain.cmake" -DANDROID_ABI=arm64-v8a -DANDROID_PLATFORM=android-28
```

Build:

```powershell
cmake --build build/native-android --config Release --parallel
```

This builds the upstream native library and the `offai_native` shared library.

The adapter currently supports engine creation/destruction, GGUF model loading,
context initialization, model unloading, loaded-state checks, and per-engine
error messages. Token generation and Dart FFI are not implemented yet.

The exported C ABI is declared in `native/include/offai_native.h`. Keep this
interface independent of llama.cpp types so the Dart side does not depend on
upstream C++ headers.

## Integration sequence

1. Build and verify llama.cpp for Android.
2. Add a small, stable C ABI adapter around the llama.cpp API.
3. Expose the adapter through Dart FFI.
4. Implement safe model lifecycle and generation cancellation.
5. Stream generated tokens into the Flutter chat screen.
6. Benchmark memory, speed, thermals, and stability on real devices.

## Memory note

A model's file size is not its full runtime memory requirement. Model weights,
context/KV cache, compute buffers, and application memory all contribute to RAM
use. Start with a small context and measure on the target device.
