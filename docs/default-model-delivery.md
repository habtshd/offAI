# Default model delivery

OffAI installs its default model automatically. Users do not need to browse
for GGUF files or manually import a model.

## Selected default model

- Model: Qwen3 1.7B
- Quantization: Q4_K_M
- File: `Qwen3-1.7B-Q4_K_M.gguf`
- Exact size: 1,282,439,552 bytes (about 1.19 GiB)
- Architecture: `qwen3`
- Parameter count: about 2.03 billion (including tied embeddings)
- Initial context target: 2,048 tokens
- Source: [tauqir02/Qwen3-1.7B-GGUF](https://huggingface.co/tauqir02/Qwen3-1.7B-GGUF)
- Download: Hugging Face HTTPS resolve URL
- SHA-256: `b7a7dfc98e59b4ceb2abaa822c683ec9c2471ff4c54db7536eaa5008c38432af`

The source model card reports that this GGUF conversion was host-validated,
including tokenization parity and inference checks with its stated llama.cpp
builds. This does not replace testing with OffAI's exact Android build and
target devices.

## Download pipeline

`offAiDefaultModel` is the checked-in model manifest.
`DefaultModelDownloader` streams the file directly to app-managed storage.
It does not buffer the complete model in RAM. The temporary `.part` file is
renamed to the final GGUF filename only after both the exact byte count and
SHA-256 checksum match.

The current URL uses the source repository's `main` branch. The checksum
prevents an altered file from being accepted, even if that branch changes.
A changed upstream artifact will fail verification and must be reviewed
before updating the manifest.

`DefaultModelSetupService` now owns the complete startup sequence: it opens the
native runtime first (so a missing packaged library does not trigger a large
download), checks the existing model by streaming its SHA-256, downloads only
when the file is absent or invalid, registers and selects it in the catalogue,
persists the catalogue, and loads it with a 2,048-token context target.

The setup page displays download progress and a retry action. A verified model
is retained if native model loading fails, so retrying does not download it again.

## Current milestone boundary

First-launch setup is wired into the Flutter app. The download is not yet
resumable, and there is no dedicated low-storage preflight. Android app-private
storage uses the path-provider plugin. The native shared library must still be
built and packaged for the target Android ABI before setup can proceed. The first setup
requires internet; after successful installation, inference is intended to
run offline.

For Android, use a modest initial context (2,048 tokens) because the KV cache
and native runtime buffers add to the model's on-disk size. A 1.28 GB model
does not imply that it will fit in 1.28 GB of RAM.
