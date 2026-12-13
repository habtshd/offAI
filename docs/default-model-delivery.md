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
- SHA-256: `b7a7dfc98e59b4ceb2abaa822c683ec9c2471ff4c54db7536eaa5008c38432af`

## Download pipeline

`DefaultModelDownloader` streams model bytes directly to an app-managed
temporary `.part` file. If a previous download was interrupted, it requests
the remaining bytes using HTTP Range, validates the server's Content-Range,
and appends only the missing portion. If the server ignores Range and sends a
full response, the downloader safely restarts the temporary file.

The final file is promoted to its GGUF name only after the exact expected byte
count and SHA-256 checksum match. A network interruption preserves the partial
file for the next retry. A wrong-size or checksum-invalid file is not
registered as an installed model.

`DefaultModelSetupService` opens the native runtime first, checks for an
already verified model, downloads only if needed, registers it in the model
catalogue, and loads it into llama.cpp. The setup page displays progress and
provides retry behavior.

The production model URL must use HTTPS. HTTP is accepted only for loopback
addresses in automated downloader tests.

## Remaining device work

The download is resumable, but there is not yet a dedicated free-storage
preflight. The native library must be built and packaged for the target
Android ABI before setup can proceed. Actual memory use and inference speed
must be measured on physical devices.
