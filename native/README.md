# OffAI native engine

The OffAI native adapter uses llama.cpp as a Git dependency. The exact upstream revision is stored in `LLAMA_CPP_VERSION`.

The Android build script (`scripts/build_android_native.ps1`) clones llama.cpp when absent, fetches the pinned commit, checks that the checkout is clean, and builds the adapter for Android `arm64-v8a`.

## Desktop validation

The native CMake project includes a CTest smoke test. It checks engine creation/destruction, unloaded-state behavior, invalid model-path handling, and safe unload behavior without requiring a large GGUF model:

~~~bash
cmake -S native -B build/native -DCMAKE_BUILD_TYPE=Release
cmake --build build/native --parallel
ctest --test-dir build/native --output-on-failure
~~~

The test is enabled for desktop builds only; Android cross-compilation builds the shared library without attempting to run a host executable.

Do not update the pinned revision casually. Before changing it, compile the C++ adapter against that revision and verify the Android shared-library build. A successful desktop compile and smoke test still do not prove Android runtime inference.
