# OffAI native engine

The OffAI native adapter uses llama.cpp as a Git dependency. The exact upstream revision is stored in `LLAMA_CPP_VERSION`.

The Android build script (`scripts/build_android_native.ps1`) clones llama.cpp when absent, fetches the pinned commit, checks that the checkout is clean, and builds the adapter for Android `arm64-v8a`.

Do not update the pinned revision casually. Before changing it, compile the C++ adapter against that revision and verify the Android shared-library build. The current pin has been checked for the llama.cpp API symbols referenced by `src/offai_native.cpp`; this source-level check is not a substitute for compiling and running it.
