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

The caller must register the returned file in `ModelCatalog` and persist
the catalogue only after download succeeds.

## Current milestone boundary

The model artifact and verified downloader are configured, but first-launch
setup is not yet wired into the app. Android app-private storage path
selection, download progress UI, retry/resume behavior, low-storage handling,
and automatic model loading remain integration tasks. The first setup
requires internet; after successful installation, inference is intended to
run offline.

For Android, use a modest initial context (2,048 tokens) because the KV cache
and native runtime buffers add to the model's on-disk size. A 1.28 GB model
does not imply that it will fit in 1.28 GB of RAM.
