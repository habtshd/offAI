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
and appends only the missing portion. The final file is promoted only after
exact size and SHA-256 verification.

Before a new or resumed download, OffAI asks the native runtime for available
storage at the app's model directory. The preflight subtracts bytes already
saved in the partial file and reserves an additional 512 MiB safety margin.
If the check cannot be performed or space is insufficient, setup stops before
starting the network transfer and explains what the user needs to do.

The native storage query uses the platform filesystem API: `statvfs` on
Android/Linux and `GetDiskFreeSpaceEx` on Windows. It reports available
bytes to the calling app where supported.

## Remaining device work

The storage check is a preflight, not a guarantee: other apps can consume
space after the check, and Android storage policies can vary by device. The
native library must still be packaged and tested on physical Android devices.
